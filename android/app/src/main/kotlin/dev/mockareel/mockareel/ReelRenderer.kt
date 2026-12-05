package dev.mockareel.mockareel

import android.content.ContentValues
import android.content.Context
import android.graphics.Matrix
import android.graphics.Bitmap
import androidx.media3.effect.Crop
import java.security.MessageDigest
import kotlin.math.*
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.GainProcessor
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.MatrixTransformation
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

@UnstableApi
class ReelRenderer(private val context: Context) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val mediaEdits = MediaEditsProcessor(context)
    private val handler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var events: EventChannel.EventSink? = null
    private var transformer: Transformer? = null
    private var pending: MethodChannel.Result? = null
    private var output: File? = null
    private var posterCache: PosterCache? = null
    private val progress = object : Runnable {
        override fun run() {
            val active = transformer ?: return
            val holder = ProgressHolder()
            if (active.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) {
                events?.success(holder.progress / 100.0)
                ExportService.progress("Encoding video…", .35 + .65 * holder.progress / 100.0)
            }
            handler.postDelayed(this, 250)
        }
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) { events = sink }
    override fun onCancel(arguments: Any?) { events = null }
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "processMedia" -> mediaEdits.process(call, result)
            "cancelMediaEdits" -> { mediaEdits.cancel(); result.success(null) }
            "thumbnail" -> worker.execute {
                try {
                    val path = thumbnail(requireNotNull(call.argument<String>("path")), call.argument<Number>("seconds")?.toDouble() ?: 0.0)
                    handler.post { result.success(path) }
                } catch (e: Exception) { handler.post { result.error("MEDIA", "Could not create a video thumbnail: ${e.message}", null) } }
            }
            "mediaCoordinates" -> worker.execute {
                val location = try {
                    MediaCoordinates.read(requireNotNull(call.argument<String>("path")), call.argument<Boolean>("video") == true)
                } catch (_: Exception) {
                    null // Unsupported files and stripped GPS tags can still be imported.
                }
                handler.post { result.success(location) }
            }
            "inspect" -> worker.execute {
                try {
                    val info = inspect(requireNotNull(call.argument<String>("path")))
                    handler.post { result.success(info) }
                } catch (e: Exception) { handler.post { result.error("MEDIA", "Cannot open this media file: ${e.message}", null) } }
            }
            "export" -> try { start(call, result) } catch (e: Exception) {
                if (pending === result) finishError("EXPORT", "Could not start export: ${e.message}")
                else result.error("EXPORT", e.message, null)
            }
            "cancel" -> { cancel(); result.success(null) }
            "saveToGallery" -> worker.execute {
                try {
                    val uri = saveToGallery(requireNotNull(call.argument<String>("path")))
                    handler.post { result.success(uri) }
                } catch (e: Exception) { handler.post { result.error("GALLERY", "Could not save to gallery: ${e.message}", null) } }
            }
            else -> result.notImplemented()
        }
    }

    private fun thumbnail(path: String, seconds: Double): String {
        val source = File(path)
        require(source.isFile && seconds.isFinite()) { "Video file is missing or its position is invalid" }
        val stamp = "$path:${source.lastModified()}:${(max(0.0, seconds) * 1000).roundToLong()}"
        val id = MessageDigest.getInstance("SHA-256").digest(stamp.toByteArray()).joinToString("") { "%02x".format(it) }
        val directory = File(context.cacheDir, "posters").apply { mkdirs() }
        val target = File(directory, "$id.jpg")
        if (target.isFile) return target.path
        val retriever = MediaMetadataRetriever()
        try {
            try {
                java.io.FileInputStream(source).use { fis ->
                    retriever.setDataSource(fis.fd)
                }
            } catch (_: Exception) {
                retriever.setDataSource(path)
            }
            val timeUs = (max(0.0, seconds) * 1_000_000).toLong()
            var bitmap = retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST)
            if (bitmap == null) {
                bitmap = retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            }
            if (bitmap == null) {
                bitmap = retriever.getFrameAtTime(timeUs)
            }
            if (bitmap == null) {
                bitmap = retriever.frameAtTime
            }
            if (bitmap == null) {
                bitmap = Bitmap.createBitmap(1080, 1920, Bitmap.Config.ARGB_8888).apply {
                    eraseColor(android.graphics.Color.rgb(24, 28, 32))
                }
            }
            try {
                val factor = min(1f, 1080f / max(bitmap.width, bitmap.height))
                val scaled = if (factor < 1) Bitmap.createScaledBitmap(bitmap, max(1, (bitmap.width * factor).roundToInt()), max(1, (bitmap.height * factor).roundToInt()), true) else bitmap
                try { target.outputStream().use { check(scaled.compress(Bitmap.CompressFormat.JPEG, 92, it)) } }
                finally { if (scaled !== bitmap) scaled.recycle() }
            } finally { bitmap.recycle() }
            return target.path
        } catch (e: Exception) { target.delete(); throw e }
        finally { try { retriever.release() } catch (_: Exception) {} }
    }

    private fun parseMp4(file: File): Triple<Double, Boolean, Pair<Int, Int>> {
        var durationSec = 0.0
        var hasAudio = false
        var width = 0
        var height = 0
        try {
            java.io.RandomAccessFile(file, "r").use { raf ->
                val len = raf.length()
                var pos = 0L
                while (pos + 8 <= len) {
                    raf.seek(pos)
                    val sizeInt = raf.readInt()
                    val type = ByteArray(4).also { raf.readFully(it) }.toString(Charsets.ISO_8859_1)
                    val boxSize = when {
                        sizeInt == 1 && pos + 16 <= len -> raf.readLong()
                        sizeInt == 0 -> len - pos
                        sizeInt > 0 -> sizeInt.toLong()
                        else -> break
                    }
                    if (boxSize < 8 || pos + boxSize > len) break
                    val headerSize = if (sizeInt == 1) 16L else 8L
                    if (type == "moov") {
                        var moovPos = pos + headerSize
                        val moovEnd = pos + boxSize
                        while (moovPos + 8 <= moovEnd) {
                            raf.seek(moovPos)
                            val subSizeInt = raf.readInt()
                            val subType = ByteArray(4).also { raf.readFully(it) }.toString(Charsets.ISO_8859_1)
                            val subBoxSize = when {
                                subSizeInt == 1 && moovPos + 16 <= moovEnd -> raf.readLong()
                                subSizeInt == 0 -> moovEnd - moovPos
                                subSizeInt > 0 -> subSizeInt.toLong()
                                else -> break
                            }
                            if (subBoxSize < 8 || moovPos + subBoxSize > moovEnd) break
                            val subHeaderSize = if (subSizeInt == 1) 16L else 8L
                            if (subType == "mvhd" && durationSec <= 0.0) {
                                raf.seek(moovPos + subHeaderSize)
                                val version = raf.readByte().toInt()
                                raf.skipBytes(3)
                                if (version == 0 && subBoxSize >= subHeaderSize + 20) {
                                    raf.skipBytes(8)
                                    val timescale = raf.readInt().toLong() and 0xFFFFFFFFL
                                    val duration = raf.readInt().toLong() and 0xFFFFFFFFL
                                    if (timescale > 0) durationSec = duration.toDouble() / timescale
                                } else if (version == 1 && subBoxSize >= subHeaderSize + 32) {
                                    raf.skipBytes(16)
                                    val timescale = raf.readInt().toLong() and 0xFFFFFFFFL
                                    val duration = raf.readLong()
                                    if (timescale > 0) durationSec = duration.toDouble() / timescale
                                }
                            } else if (subType == "trak") {
                                var trakPos = moovPos + subHeaderSize
                                val trakEnd = moovPos + subBoxSize
                                while (trakPos + 8 <= trakEnd) {
                                    raf.seek(trakPos)
                                    val tSize = raf.readInt().toLong() and 0xFFFFFFFFL
                                    val tType = ByteArray(4).also { raf.readFully(it) }.toString(Charsets.ISO_8859_1)
                                    if (tSize < 8 || trakPos + tSize > trakEnd) break
                                    if (tType == "tkhd" && (width == 0 || height == 0)) {
                                        raf.seek(trakPos + 8)
                                        val v = raf.readByte().toInt()
                                        val skip = if (v == 0) 76 else 88
                                        if (tSize >= 8 + skip + 8) {
                                            raf.skipBytes(skip)
                                            val wFixed = raf.readInt()
                                            val hFixed = raf.readInt()
                                            val w = wFixed shr 16
                                            val h = hFixed shr 16
                                            if (w > 0 && h > 0) {
                                                width = w
                                                height = h
                                            }
                                        }
                                    } else if (tType == "mdia") {
                                        var mdiaPos = trakPos + 8
                                        val mdiaEnd = trakPos + tSize
                                        while (mdiaPos + 8 <= mdiaEnd) {
                                            raf.seek(mdiaPos)
                                            val mSize = raf.readInt().toLong() and 0xFFFFFFFFL
                                            val mType = ByteArray(4).also { raf.readFully(it) }.toString(Charsets.ISO_8859_1)
                                            if (mSize < 8 || mdiaPos + mSize > mdiaEnd) break
                                            if (mType == "hdlr" && mSize >= 16) {
                                                raf.seek(mdiaPos + 16)
                                                val handler = ByteArray(4).also { raf.readFully(it) }.toString(Charsets.ISO_8859_1)
                                                if (handler == "soun") {
                                                    hasAudio = true
                                                }
                                                break
                                            }
                                            mdiaPos += mSize
                                        }
                                    }
                                    trakPos += tSize
                                }
                            }
                            moovPos += subBoxSize
                        }
                        break
                    }
                    pos += boxSize
                }
            }
        } catch (_: Exception) {}
        return Triple(durationSec, hasAudio, width to height)
    }

    private fun isAdtsAac(file: File): Boolean {
        return try {
            java.io.FileInputStream(file).use { fis ->
                val b0 = fis.read()
                val b1 = fis.read()
                b0 == 0xFF && (b1 and 0xF6) == 0xF0
            }
        } catch (_: Exception) { false }
    }

    private fun inspect(path: String): Map<String, Any> {
        val file = File(path)
        require(file.isFile) { "File is missing" }
        var width = 0
        var height = 0
        var rotation = 0
        var durationSec = 0.0
        var hasAudio = false
        val retriever = MediaMetadataRetriever()
        try {
            try {
                java.io.FileInputStream(file).use { fis ->
                    retriever.setDataSource(fis.fd)
                }
            } catch (_: Exception) {
                retriever.setDataSource(path)
            }
            width = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
            height = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
            rotation = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            durationSec = (retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toDoubleOrNull() ?: 0.0) / 1000.0
            val rawAudio = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO)
            if (rawAudio != null && (rawAudio.equals("yes", ignoreCase = true) || rawAudio == "1" || rawAudio.equals("true", ignoreCase = true) || (rawAudio.isNotEmpty() && !rawAudio.equals("no", ignoreCase = true)))) {
                hasAudio = true
            }
            val mime = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_MIMETYPE)
            if (mime?.startsWith("audio/") == true) {
                hasAudio = true
            }
        } catch (_: Exception) {
            // MediaMetadataRetriever can fail on unusual audio streams or MP4 headers
        } finally {
            try { retriever.release() } catch (_: Exception) {}
        }

        if (!hasAudio || durationSec <= 0.0 || (width == 0 && height == 0)) {
            val extractor = MediaExtractor()
            try {
                try {
                    java.io.FileInputStream(file).use { fis ->
                        extractor.setDataSource(fis.fd)
                    }
                } catch (_: Exception) {
                    extractor.setDataSource(path)
                }
                for (i in 0 until extractor.trackCount) {
                    val format = extractor.getTrackFormat(i)
                    val mime = format.getString(MediaFormat.KEY_MIME) ?: ""
                    if (mime.startsWith("audio/") || mime.contains("mp4a") || mime.contains("aac")) {
                        hasAudio = true
                        if (durationSec <= 0.0 && format.containsKey(MediaFormat.KEY_DURATION)) {
                            durationSec = format.getLong(MediaFormat.KEY_DURATION) / 1_000_000.0
                        }
                        if (durationSec <= 0.0) {
                            try {
                                extractor.selectTrack(i)
                                extractor.seekTo(Long.MAX_VALUE, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                                val lastSampleTime = extractor.sampleTime
                                if (lastSampleTime > 0) {
                                    durationSec = lastSampleTime / 1_000_000.0
                                }
                                extractor.unselectTrack(i)
                            } catch (_: Exception) {}
                        }
                    } else if (mime.startsWith("video/")) {
                        if (durationSec <= 0.0 && format.containsKey(MediaFormat.KEY_DURATION)) {
                            durationSec = format.getLong(MediaFormat.KEY_DURATION) / 1_000_000.0
                        }
                        if (width == 0 && format.containsKey(MediaFormat.KEY_WIDTH)) {
                            width = format.getInteger(MediaFormat.KEY_WIDTH)
                        }
                        if (height == 0 && format.containsKey(MediaFormat.KEY_HEIGHT)) {
                            height = format.getInteger(MediaFormat.KEY_HEIGHT)
                        }
                    }
                }
            } catch (_: Exception) {
            } finally {
                try { extractor.release() } catch (_: Exception) {}
            }
        }

        if (!hasAudio || durationSec <= 0.0) {
            val (mp4Duration, mp4Audio, mp4Dims) = parseMp4(file)
            if (durationSec <= 0.0 && mp4Duration > 0.0) durationSec = mp4Duration
            if (!hasAudio && mp4Audio) hasAudio = true
            if (width == 0 && mp4Dims.first > 0) width = mp4Dims.first
            if (height == 0 && mp4Dims.second > 0) height = mp4Dims.second
        }

        if (!hasAudio && isAdtsAac(file)) {
            hasAudio = true
            if (durationSec <= 0.0 && file.length() > 0) {
                durationSec = max(1.0, file.length() / 16000.0)
            }
        }

        return mapOf(
            "duration" to durationSec,
            "width" to if (rotation % 180 == 0) width else height,
            "height" to if (rotation % 180 == 0) height else width,
            "hasAudio" to hasAudio,
            "size" to file.length()
        )
    }

    private fun constantGain(volume: Float): List<AudioProcessor> =
        if (volume >= 0.999f) emptyList() else listOf(GainProcessor(object : GainProcessor.GainProvider {
            override fun getGainFactorAtSamplePosition(samplePosition: Long, sampleRate: Int) = volume
            override fun isUnityUntil(samplePosition: Long, sampleRate: Int): Long = C.TIME_UNSET
        }))

    private fun buildSceneItems(
        clips: List<Map<String, Any>>, overlays: List<String>, posters: List<String>, cache: PosterCache,
        frames: List<List<String>>, transitions: List<Number>, overlayDurations: List<Number>,
        clipAudioVolume: Float, fileHasAudio: (String) -> Boolean,
    ): Pair<List<EditedMediaItem>, Boolean> {
        require(frames.size == clips.size && transitions.size == clips.size) { "Missing feed scene plan" }
        frames.flatten().forEach { require(File(it).isFile) { "A feed UI frame is missing" } }
        var anyClipAudio = false
        val result = clips.flatMapIndexed { index, clip ->
            val total = (clip["duration"] as Number).toDouble()
            require(total.isFinite() && total > 0 && total <= 30) { "Invalid scene duration" }
            require(File(overlays[index]).isFile) { "A feed overlay is missing" }
            val video = clip["isVideo"] == true
            val loop = clip["loopSource"] == true && video
            val trim = (clip["trimStart"] as? Number)?.toDouble() ?: 0.0
            val available = if (loop) min((clip["loopDuration"] as Number).toDouble(), (clip["sourceDuration"] as Number).toDouble() - trim) else total
            require(available > 0) { "Invalid source duration" }
            val clipPath = clip["path"] as String
            val keepClipAudio = video && clip["muted"] != true && clip["keepAudio"] != false &&
                clipAudioVolume > 0f && fileHasAudio(clipPath)
            val clipAudioProcessors = if (keepClipAudio) {
                anyClipAudio = true
                constantGain(clipAudioVolume)
            } else {
                emptyList()
            }
            val (sw, sh) = cache.dimensions(posters[index])
            val aspect = sw.toFloat() / sh
            val cardAspect = 1080f / 1920f
            val zoom = ((clip["zoom"] as? Number)?.toFloat() ?: 1f).coerceIn(1f, 3f)
            val pan = ((clip["panX"] as? Number)?.toFloat() ?: 0f).coerceIn(-1f, 1f)
            val fx = min(1f, cardAspect / aspect) / zoom
            val fy = min(1f, aspect / cardAspect) / zoom
            val cx = pan * (1 - fx)
            val items = mutableListOf<EditedMediaItem>()
            var offset = 0.0
            while (offset < total - .0001) {
                val segment = min(available, total - offset)
                val sceneOffset = offset
                val media = MediaItem.Builder().setUri(Uri.fromFile(File(clipPath)))
                if (video) media.setClippingConfiguration(MediaItem.ClippingConfiguration.Builder()
                    .setStartPositionMs((trim * 1000).roundToLong())
                    .setEndPositionMs(((trim + segment) * 1000).roundToLong()).build())
                else media.setImageDurationMs((segment * 1000).roundToLong())
                val clock = ClipClock()
                val transition = transitions[index].toDouble()
                val overlayDuration = overlayDurations.getOrNull(index)?.toDouble() ?: (if (transition > 0) transition else total)
                val effects = listOf<androidx.media3.common.Effect>(
                    Crop(cx - fx, cx + fx, -fy, fy),
                    Presentation.createForWidthAndHeight(1080, 1920, Presentation.LAYOUT_SCALE_TO_FIT),
                    MatrixTransformation { timeUs ->
                        clock.begin(timeUs)
                        val localElapsed = sceneOffset + clock.elapsed(timeUs)
                        val entryFrames = clip["entryFrames"] as? FloatArray
                        val entry = if (entryFrames != null && localElapsed < transition) {
                            StreetviewMotion.frame(entryFrames, localElapsed, 1)[0]
                        } else 0f
                        Matrix().apply {
                            val cameraFrames = clip["cameraFrames"] as? FloatArray
                            val planeFrames = clip["orbitPlaneFrames"] as? List<*>
                            if (!planeFrames.isNullOrEmpty()) {
                                val frame = (localElapsed * M3Motion.EXPORT_FPS).roundToInt().coerceIn(0, planeFrames.lastIndex)
                                val coefficients = planeFrames[frame] as List<*>
                                setValues(FloatArray(9) { (coefficients[it] as Number).toFloat() })
                            } else if (cameraFrames != null && cameraFrames.isNotEmpty()) {
                                setValues(StreetviewMotion.frame(cameraFrames, localElapsed, 9))
                            }
                            val expand = clip["containerExpand"] as? Map<*, *>
                            val expandDur = (expand?.get("duration") as? Number)?.toDouble() ?: 0.0
                            val expandFrames = expand?.get("frames") as? FloatArray
                            if (expandFrames != null && expandFrames.isNotEmpty() && localElapsed < expandDur) {
                                val tr = StreetviewMotion.frame(expandFrames, localElapsed, 3)
                                postScale(tr[0], tr[0])
                                postTranslate(tr[1], tr[2])
                            }
                            val searchEnter = (clip["searchEnterDuration"] as? Number)?.toDouble() ?: 0.0
                            val searchFrames = clip["searchFrames"] as? FloatArray
                            if (searchFrames != null && localElapsed < searchEnter) {
                                val scale = StreetviewMotion.frame(searchFrames, localElapsed, 1)[0]
                                postScale(scale, scale)
                            }
                            val windowFrames = clip["windowMotion"] as? FloatArray
                            if (windowFrames != null) {
                                val tr = if (localElapsed >= total) {
                                    windowFrames.copyOfRange(windowFrames.size - 3, windowFrames.size)
                                } else {
                                    StreetviewMotion.frame(windowFrames, localElapsed, 3, windowFrames.size / 3 - 1)
                                }
                                postScale(tr[0], tr[0])
                                postTranslate(tr[1], tr[2])
                            }
                            postTranslate(0f, -2 * entry / 640f)
                        }
                    },
                    OverlayEffect(listOf(FeedFrameOverlay(overlays[index], frames[index], clock, sceneOffset, overlayDuration)))
                )
                val itemBuilder = EditedMediaItem.Builder(media.build())
                    .setFrameRate(M3Motion.EXPORT_FPS)
                    .setRemoveAudio(!keepClipAudio)
                    .setEffects(Effects(clipAudioProcessors, effects))
                if (!video) itemBuilder.setDurationUs((segment * 1000).roundToLong() * 1000L)
                items.add(itemBuilder.build())
                offset += segment
            }
            items
        }
        return result to anyClipAudio
    }

    private fun start(call: MethodCall, result: MethodChannel.Result) {
        check(transformer == null && pending == null) { "An export is already running" }
        val clips = requireNotNull(call.argument<List<Map<String, Any>>>("clips"))
        val overlays = requireNotNull(call.argument<List<String>>("overlays"))
        require(clips.isNotEmpty() && clips.size == overlays.size) { "Add media before exporting" }
        // Validate all inputs before creating the output, so failures never look like completed videos.
        clips.forEach { require(File(it["path"] as String).isFile) { "A source media file is missing" } }
        val starts = requireNotNull(call.argument<List<String>>("posters"))
        val ends = requireNotNull(call.argument<List<String>>("endPosters"))
        require(starts.size == clips.size && ends.size == clips.size) { "Missing scene thumbnails" }
        val layout = SheetLayout.from(requireNotNull(call.argument<Map<String, Number>>("layout")))
        val introFrames = call.argument<List<String>>("introFrames") ?: emptyList()
        val slideFrames = call.argument<List<List<String>>>("slideFrames") ?: emptyList()
        val introSeconds = call.argument<Number>("sheetIntroSeconds")?.toDouble() ?: 0.0
        require(introSeconds.isFinite() && introSeconds in 0.0..2.0) { "Invalid reveal duration" }
        val introOffsets = call.argument<FloatArray>("introOffsets") ?: floatArrayOf()
        require(introOffsets.size == introFrames.size) { "Invalid opening frame plan" }
        val intro = SheetMotion(introSeconds, introOffsets)
        introFrames.forEach { require(File(it).isFile) { "An intro frame is missing" } }
        slideFrames.flatten().forEach { require(File(it).isFile) { "A slide frame is missing" } }
        val backgroundColor = call.argument<Number>("backgroundColor")?.toInt() ?: android.graphics.Color.WHITE
        val progressColor = call.argument<Number>("progressColor")?.toInt() ?: android.graphics.Color.rgb(26, 115, 232)
        val clipAudioVolume = (call.argument<Number>("clipAudioVolume")?.toFloat() ?: 0f).coerceIn(0f, 1f)
        val hasAudioCache = mutableMapOf<String, Boolean>()
        val fileHasAudio: (String) -> Boolean = { path ->
            hasAudioCache.getOrPut(path) {
                try { inspect(path)["hasAudio"] == true } catch (_: Exception) { false }
            }
        }
        var globalStart = 0.0
        val cards = clips.mapIndexed { i, c -> CardSpec(
            layout.gallery.width() * ((c["cardWidth"] as? Number)?.toFloat() ?: .78f).coerceIn(.45f, 1f),
            layout.gallery.height() * ((c["cardHeight"] as? Number)?.toFloat() ?: 1f).coerceIn(.55f, 1f),
            ((c["zoom"] as? Number)?.toFloat() ?: 1f).coerceIn(1f, 3f),
            ((c["panX"] as? Number)?.toFloat() ?: 0f).coerceIn(-1f, 1f), starts[i], ends[i]) }
        pending = result
        val cache = PosterCache(); posterCache = cache
        var anyClipAudio = false
        val sceneFrames = call.argument<List<List<String>>>("sceneFrames")
        val items = if (sceneFrames != null) {
            val (built, hasAudio) = buildSceneItems(clips, overlays, starts, cache,
                sceneFrames,
                call.argument<List<Number>>("transitions") ?: emptyList(),
                call.argument<List<Number>>("overlayDurations") ?: emptyList(),
                clipAudioVolume, fileHasAudio)
            anyClipAudio = hasAudio
            built
        } else {
            val slideTransitions = requireNotNull(call.argument<List<Number>>("slideTransitions"))
            require(slideTransitions.size == clips.size) { "Invalid card transition plan" }
            val spring = requireNotNull(call.argument<List<Number>>("slideSpring"))
            require(spring.size == 3) { "Invalid card motion curve" }
            val scroll = ScrollMotion(M3Spring(spring[0].toDouble(), spring[1].toDouble(), spring[2].toDouble()))
            clips.mapIndexed { index, clip ->
                val sceneStart = globalStart
                globalStart += (clip["duration"] as Number).toDouble()
                val durationMs = ((clip["duration"] as Number).toDouble() * 1000).toLong()
                require(durationMs in 1..30000) { "Invalid clip duration" }
                val isVideo = clip["isVideo"] == true
                val clipPath = clip["path"] as String
                val keepClipAudio = isVideo && clip["muted"] != true && clip["keepAudio"] != false &&
                    clipAudioVolume > 0f && fileHasAudio(clipPath)
                val clipAudioProcessors = if (keepClipAudio) {
                    anyClipAudio = true
                    constantGain(clipAudioVolume)
                } else {
                    emptyList()
                }
                val media = MediaItem.Builder().setUri(Uri.fromFile(File(clipPath)))
                if (isVideo) {
                    val startMs = ((clip["trimStart"] as Number).toDouble() * 1000).toLong()
                    media.setClippingConfiguration(MediaItem.ClippingConfiguration.Builder()
                        .setStartPositionMs(startMs).setEndPositionMs(startMs + durationMs).build())
                } else { media.setImageDurationMs(durationMs) }
                val overlayFile = File(overlays[index])
                require(overlayFile.isFile) { "Could not read the place overlay" }
                val card = cards[index]
                val (sourceWidth, sourceHeight) = cache.dimensions(starts[index])
                val aspect = sourceWidth.toFloat() / sourceHeight
                val cardAspect = card.width / card.height
                val fractionX = min(1f, cardAspect / aspect) / card.zoom
                val fractionY = min(1f, aspect / cardAspect) / card.zoom
                val centerX = card.panX * (1 - fractionX)
                val transition = slideTransitions[index].toDouble()
                val clock = ClipClock()
                val cardWidth = max(2, (card.width / 2).roundToInt() * 2)
                val cardHeight = max(2, (card.height / 2).roundToInt() * 2)
                val effects = mutableListOf<androidx.media3.common.Effect>(
                    Crop(centerX - fractionX, centerX + fractionX, -fractionY, fractionY),
                    Presentation.createForWidthAndHeight(cardWidth, cardHeight, Presentation.LAYOUT_SCALE_TO_FIT),
                    Presentation.createForWidthAndHeight(layout.width, layout.height, Presentation.LAYOUT_SCALE_TO_FIT),
                    MatrixTransformation { timeUs ->
                        clock.begin(timeUs)
                        val entry = if (index == 0) 0f else scroll.entryOffset(cards[index - 1].width, layout.gap, clock.elapsed(timeUs), transition)
                        val scale = card.width / layout.width
                        val x = 2 * (layout.gallery.left + entry + card.width / 2) / layout.width - 1
                        val shift = intro.offset(sceneStart + clock.elapsed(timeUs)) * layout.scale
                        val y = 1 - 2 * (layout.gallery.centerY() + shift) / layout.height
                        Matrix().apply { postScale(scale, scale); postTranslate(x, y) }
                    },
                    OverlayEffect(listOf(ScrollOverlay(layout, cards, index, transition, overlayFile.path, cache, clock, sceneStart, durationMs / 1000.0, intro, scroll, introFrames, backgroundColor, progressColor, slideFrames.getOrElse(index) { emptyList() })))
                )
                val itemBuilder = EditedMediaItem.Builder(media.build())
                    .setFrameRate(M3Motion.EXPORT_FPS)
                    .setRemoveAudio(!keepClipAudio)
                    .setEffects(Effects(clipAudioProcessors, effects))
                if (!isVideo) itemBuilder.setDurationUs(durationMs * 1000L)
                itemBuilder.build()
            }
        }
        val primarySequence = if (anyClipAudio) {
            EditedMediaItemSequence.withAudioAndVideoFrom(items)
        } else {
            EditedMediaItemSequence.Builder(items).build()
        }
        val sequences = mutableListOf(primarySequence)
        val music = call.argument<Map<String, Any>>("music")
        if (music != null) {
            val path = music["path"] as String
            require(File(path).isFile) { "The music file is missing. Replace or remove it in Audio." }
            val volume = ((music["volume"] as? Number)?.toFloat() ?: .7f).coerceIn(0f, 1f)
            val fadeOutMs = ((music["fadeOutSeconds"] as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 5.0) * 1000.0
            @Suppress("UNCHECKED_CAST")
            val segments = AudioMix.decodeMusicSegments(music.getValue("segments") as List<Map<String, Number>>)
            if (segments.isNotEmpty()) {
                val totalAudioMs = segments.last().let { it.timelineOffsetMs + (it.endMs - it.startMs) }.toDouble()
                val musicItems = segments.map { seg ->
                    val gain = GainProcessor(object : GainProcessor.GainProvider {
                        override fun getGainFactorAtSamplePosition(samplePosition: Long, sampleRate: Int): Float {
                            val elapsedMs = if (sampleRate > 0) samplePosition * 1000.0 / sampleRate else 0.0
                            return AudioMix.fadeOutGain(seg.timelineOffsetMs + elapsedMs, totalAudioMs, volume, fadeOutMs)
                        }
                        override fun isUnityUntil(samplePosition: Long, sampleRate: Int): Long =
                            if (AudioMix.isUnity(volume, fadeOutMs)) C.TIME_END_OF_SOURCE else C.TIME_UNSET
                    })
                    val audio = MediaItem.Builder().setUri(Uri.fromFile(File(path)))
                        .setClippingConfiguration(MediaItem.ClippingConfiguration.Builder()
                            .setStartPositionMs(seg.startMs).setEndPositionMs(seg.endMs).build()).build()
                    EditedMediaItem.Builder(audio).setRemoveVideo(true)
                        .setEffects(Effects(listOf(gain), emptyList())).build()
                }
                sequences.add(EditedMediaItemSequence.withAudioFrom(musicItems))
            }
        }
        val composition = Composition.Builder(sequences)
            .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL).build()
        val directory = File(context.filesDir, "exports").apply { mkdirs() }
        output = File(directory, "Mockareel-${System.currentTimeMillis()}.mp4")
        transformer = Transformer.Builder(context).setVideoMimeType(MimeTypes.VIDEO_H264).setAudioMimeType(MimeTypes.AUDIO_AAC)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    val path = output?.absolutePath
                    events?.success(1.0)
                    ExportService.progress("Export complete", 1.0)
                    val callback = pending
                    clear(deleteOutput = false)
                    callback?.success(path)
                }
                override fun onError(composition: Composition, exportResult: ExportResult, exception: ExportException) {
                    finishError("EXPORT", "Export failed (${exception.errorCodeName}): ${exception.cause?.message ?: exception.message}")
                }
            }).build()
        transformer!!.start(composition, output!!.absolutePath)
        ExportService.progress("Encoding video…", .35)
        handler.post(progress)
    }

    private fun finishError(code: String, message: String) {
        val callback = pending
        transformer?.cancel()
        clear(deleteOutput = true)
        callback?.error(code, message, null)
    }
    private fun clear(deleteOutput: Boolean) {
        handler.removeCallbacks(progress)
        transformer = null
        pending = null
        posterCache?.close(); posterCache = null
        if (deleteOutput) {
            output?.delete()

        }
        output = null
    }

    fun cancel() { mediaEdits.cancel(); if (pending != null) finishError("CANCELLED", "Export cancelled") }
    fun close() { cancel(); mediaEdits.close(); worker.shutdown() }

    private fun saveToGallery(path: String): String {
        // Android 10+ scoped storage needs no broad storage permission.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw UnsupportedOperationException("Use Share video to save to Files on Android 7–9")
        }
        val source = File(path)
        require(source.isFile && source.length() > 0) { "Exported video is missing" }
        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, source.name)
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            put(MediaStore.Video.Media.RELATIVE_PATH, "Movies/Mockareel")
            put(MediaStore.Video.Media.IS_PENDING, 1)
        }
        val resolver = context.contentResolver
        val uri = requireNotNull(resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values))
        try {
            requireNotNull(resolver.openOutputStream(uri)).use { sink -> source.inputStream().use { it.copyTo(sink) } }
            values.clear(); values.put(MediaStore.Video.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return uri.toString()
        } catch (e: Exception) { resolver.delete(uri, null, null); throw e }
    }
}
