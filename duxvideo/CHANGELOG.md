## v0.7.0

- `[feat]` Audio & Subtitle `DDropdown` selectors with live `MediaPlayer` track switching and external subtitle file picker
- `[feat]` Subtitle appearance customization in Settings (container toggle, color, opacity, corner radius, font size, text color)
- `[feat]` Session restoration remembering last video, queue/playlist/folder, timestamp, playback speed, audio track, and subtitle track
- `[feat]` Picture-in-Picture (PIP) playback window
- `[feat]` Media Codec diagnostics category in Settings (supported, installed, missing, unsupported codecs)
- `[feat]` Keyboard shortcuts `C` (subtitles), `X` (audio), `Z` (loop), `F` (fullscreen) with toast feedback and right-click context menu
- `[feat]` Per-playlist shuffle/loop persistence, sort popup (`A-Z`, `Z-A`, `Reverse`), and playlist drawer animations
- `[fix]` Renamed `dankvideo` → `duxvideo` and updated App IDs for dynamic theme icons
- `[fix]` Fixed locked-state playlist/queue pill click opening the sidebar, single-video playback controls, special-character URL encoding, and rounded thumbnail clipping
- `[fix]` Updated README with app logo and trimmed feature list

## v0.6.0

- `[feat]` Complete Redesign for Settings, Entire App (Library, Albums, Playlists, Video Player), and Sidebar
- `[feat]` Added Customizable Sidebar & its variants (Icons only, Below icons, Next to icons, Floating sidebar)
- `[feat]` Added Appearance Settings similar to DFiles
- `[feat]` Dedicated Settings Category for keyboard shortcuts
- `[feat]` Quick Access section, Add Folder button, and custom tinted pin button on Video Albums page
- `[feat]` Matched Video Albums grid to Gallery `AlbumCard` UI (2x2 thumbnail preview, centered text, hover scale)
- `[feat]` Renamed "Folders" to "Albums" in sidebar and settings
- `[feat]` Added **Include hidden files** toggle and unified Filter & Sort popup
- `[fix]` Persisted pinned folders, filter/sort settings, and enabled search on Video Albums page
- `[fix]` Removed duplicate QML IDs and fixed `VideoGalleryView` brace nesting
