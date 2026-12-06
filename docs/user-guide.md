# Using Mockareel

[← README](../README.md)

## Project library

The app opens to a grid of saved projects with previews of their output. **New project** opens the template gallery: choose **Maps place story**, **TikTok FYP scroll**, or **[Streetview journey](streetview.md)**. The library labels their project types **Maps Story**, **FYP Scroll**, and **Street View**. The editor’s back arrow returns to the library and saves your changes. Import portable backups with the file icon in the library. Existing Maps projects remain available after upgrading.

## Editor workspace

New projects open in **Clips**. Returning projects open on the last tab you used. On phones, the **Timeline** sits between the preview and inspector. On wider screens it spans both panels underneath. Use **Expand preview** beside the playback controls for a closer look, then **Show editing controls** to return. The playback bar provides a scrubber when the timeline is hidden. The preview and timeline give way to the keyboard when you type.

Tap a clip in the timeline to show its name and properties in the inspector. Drag its handle to reorder, or select it and use **Clip order → Move earlier** or **Move later**. Tap or drag on the time ruler to seek. When the ruler has focus, the left and right arrow keys move one frame at a time. The timecode shows the playhead time, frame number, and export frame rate. For longer reels, swipe the media track sideways to see later clips. Tap a numeric field to type an exact value, or drag it left or right to adjust it. Focused values also respond to the left and right arrow keys.

## TikTok FYP scroll

- **Clips** is where you add and reorder posts. Duration is always visible for the selected post. Expand **Timing** for trim or GIF looping, **Framing** for crop and zoom, or **Post identity**, **Caption**, and **Post stats** for post details. Use **Remove post** to remove it and **Undo** to restore it.
- **Scene** controls the opening, swipe timing and ending. A blank search skips the search scene. **Home screen & status bar** appears when the opening or ending uses the home screen.
- **Audio** controls background music and original video audio. Select a track to unlock start offset, loop and fade-out.
- **Export → Export video** renders a 1080 × 1920 MP4 at 60 fps. The export monitor shows progress and a scene preview while Android encodes the reel. Save or share the video when it finishes.

### Home-screen controls

| Preset | Layout |
| --- | --- |
| iPhone · Classic iOS | Five-row app grid, centered status-bar clock, page dots and a translucent, labeled four-app dock. No large dashboard clock or widgets. |
| Google Pixel | Compact date/weather, open wallpaper, a row of folders/apps, a five-app dock, bottom search bar and gesture handle. |
| Samsung · One UI | Weather card and briefing/health pills, search bar, four-column apps, dock and three-button navigation. |
| Android | The original generic eight-slot layout. |

**Home apps & dock** edits the reference presets' labels and vector icons separately for each OS. A blank label hides a grid slot; the feed launch tile remains visible while icons are enabled. **Feed launch tile** moves the feed app by swapping tiles and changes the animation target. Standard Android retains its original eight-slot controls.

**Show mock app icons** toggles the grid, dock and launcher navigation. Other switches apply to the selected preset's date/weather, widgets and status bar. Weather values and widget text are manually editable mock data. iPhone's AM/PM selector can also be set to no suffix.

When using an existing screenshot/recording, **Use media without overlays** hides all mock chrome and removes dimming. Original label/icon choices are retained when hidden. Home hold duration remains editable.

Autosave and `.mockareel` backups include all per-post fields, avatars, home media, sequence settings and music. No account or network connection is needed for this template. These are editable visual mockups; the buttons do not navigate to live social profiles.


## Streetview journey

Create a simulated Street View journey from ordinary photos, videos and supported GIFs. Each media item keeps its own location, captured map, overlays, camera motion and transition. Start on a Maps screen, then use directional arrow movement or return through Maps between items. Expand **Street View settings** in **Clips** to edit the selected clip. Open **Journey timing and ending** in **Scene** to edit the reel. See the [Streetview guide](streetview.md) for timing, lens effects and photo blur controls.

## Maps place story

The template follows the supplied screen recording: a map header (or optional photo), a white place sheet with editable details and teal action chips, and a horizontal gallery of rounded cards that scrolls left, snaps a card fully into view, then holds. Tabs, a place-specific footer button and hours stay fixed beneath the gallery. Movable text layers and decorative story controls can be added. The editor uses the selected app color theme and a thumbnail timeline with a selected-clip inspector.

- **Clips** shows the selected clip's duration and caption. Expand **Timing** for trim or GIF looping and **Framing** for card size, zoom and crop.
- **Scene** holds the place details and header. Choose a map or photo header to see its options. Expand **Motion** to set the opening reveal and slide speed. **More place details**, **Look**, **Place buttons**, and **Featured review** reveal additional settings. Use **Text overlays** to add and position text layers.
- **Audio** holds clip volume and optional background music. **Timing & loop** appears after you add a track and includes trim, looping and fade-out.
- **Export → Export video** renders the MP4. If a map capture is missing, the export sheet links to its setup. **More formats** holds transparent template and full snapshot PNG options.
- **More project options** holds rename, portable backup, and **Advanced · Google Maps**. Changes save automatically. If saving fails, tap **Retry**.

Projects autosave, including when leaving the app. The library opens and creates projects. Portable `.mockareel` backups include originals, timings, framing, captions, header selection, music, text layers, map image, opening animation, featured review and output theme; they can be imported on another device. Older projects open with default framing.

During feed and Streetview exports, identical static holds share their prepared images. Loading animations, M3 ink ripples, container transforms and swipes retain their full 60 fps samples; output remains 1080×1920. The amount of time saved depends on the scene durations and the device encoder.

GIFs animate in preview and export. In **Clips**, set duration and open **Timing** for start offset and **Loop GIF**. Looping is on by default to fill the clip. Turn it off to select a single source segment. Existing GIF photos are detected automatically, even with a misleading filename extension. Originals, timing and loop choices remain in project storage and backups. [GIF timing and caching](gifs.md).

The Maps and FYP live previews preload the next card and hold outgoing media on its last frame during a slide. By default, preview playback loops. Pause and scrub to inspect a transition, or use Restart to return to the beginning.

## Appearance and background export

Open **Settings** from the project library to choose the editor color scheme.
The selected preset is saved on the device. It changes the editor's appearance;
each project's output Light/Dark setting remains independent. Decorative story
controls in Maps output can be enabled individually.

On Android, MP4 export uses a foreground service during preparation and encoding.
Allow the notification prompt to see live progress and the completion notification.
You can switch apps or lock the screen while the job runs; tap the notification
to return. Denying notification permission hides drawer progress, but does not
cancel the job. Enable notifications in Android settings to show it again.

Use **Cancel export** in the app to stop the job. Force-stopping the app or an OS
process termination can interrupt it; interrupted jobs do not automatically resume.
