# Warm Gun — the phone satellite

Warm Gun does what one of Fun Time's Satellite Funestras does — an endless,
auto-advancing run of the library's videos with four gestures — on an
iPhone away from home, and on the owner's Mac. No OSR2 and no
dashboard; voice commands came later (2026-11-30), in Fun Time's words. This file holds the decisions in force; change one with the owner,
not alone.

## What it plays

- **Three kinds of item, one catalog, read from the library's layout.** The
  library keeps every item under `items/<stage>/<kind>/<2D or VR>/<geometry>/<AI
  or non_AI>/<made by>/<folder>/…` (app_support's `library_layout`). The
  phone plays every 2D item once, as its original wherever the original is
  there, and as its enhanced copy only where it has no original: an enhanced
  copy's original is the same name in `originals` with its processing
  suffixes stripped, as `library_layout.original_of` pairs them. The owner
  asked for "the non-upscaled ones" (2026-08-23: an AI original was about
  2 MB, its Topaz copy about 256 MB), and on 2026-12-11 for every video in
  the library to have one entry, its original when there is one. An
  Origenerator item in Genau's folder never sent to Genau is left out: Evolver enhances one
  only once it is sent, so its original plays only beside an enhanced copy
  (the owner's decision, 2026-12-11), unless pCloud failed to list that
  enhanced folder, when they all stay rather than all vanish. A catalog path is the item's path from the library root.
  A video's geometry is the folder it is filed in, and a non-AI video filed
  among `clips` is an excerpt, among `full` a full-length video.
- **The library is found, never typed.** It is the one folder in the
  account holding both `items` and `metadata`, so a folders-only listing
  finds it; a parked copy under an underscore folder loses to the live tree.
  A launch checks the remembered folder still has that geometry and looks again
  when it does not. pCloud refuses a recursive listing of the root (1101), so
  the hunt descends one shallow level at a time from there. Genau's folder
  under each stage is found the same way, as the one that is neither
  `videos` nor `images`.
- **One recursive `listfolder` per folder played from** becomes a `Catalog`
  persisted on the device, refreshed in the background at each launch and
  each time the app comes back on screen (the owner's ask, 2026-12-28: a
  phone keeps an app for days without a launch), one look at a time. Every
  rebuild is in memory, with no network on a tap. A refresh that any of
  those listings cut short changes nothing once there is a catalog, rather
  than taking a whole folder's videos out until the next one. A refresh
  never reshuffles the run in progress: what left the library is pruned, and
  new arrivals join at the next rebuild he asks for, except in Latest, where
  each one the filters let through is up next, the newest first, as Fun
  Time's `fun_time/latest_arrivals.py` does (the owner's ask, 2026-12-28);
  during an Action or Seed loop they wait until it is over.
- **The sidecars are kept as the mirror wrote them.** The device saves each
  sidecar's own bytes and reads them at launch, and fetches a sidecar again
  only when the mirror lists it as written since. A copy saved as what one version read would
  hide a field the next version reads until some sidecar changed, which is
  how the action buttons came up empty on 2026-11-07.
- **The AI videos' records come from Origenerator's gallery.** The gallery
  holds the records of the AI videos' enhanced copies and Genau's AI items,
  and Origenerator copies it into one file among Warm Gun's own data,
  `app_data/warm_gun/gallery_records.json`, keyed by each enhanced copy's path from the
  library root and shaped as a sidecar per video; an AI original takes the
  record of its enhanced copy, or the one under its own path when it has no
  enhanced copy (2026-12-28: without that, those videos had no actions). Every other video's record is its sidecar,
  `metadata/` followed by the video's path below `items/`, as `.json`. The phone fetches that
  file whenever the mirror lists it as written since it was kept, or a video
  is there now that it was not read for, takes
  every AI video's record from it, and fetches sidecars only for the other
  videos, whether or not the file is there.
- **What type a video is comes from the desktop.** Its record carries one of
  `genau_flick` / `excerpt` / `short` / `full_length` (`video.type`), and `VideoType` is that field's
  vocabulary, so a video is the same type here as in Fun Time. For a video
  whose record has not arrived, the folder it is filed in stands in. A video's actions are a different
  axis, the action buttons'; they never decide a type.
- **The action buttons are the labels on the records.** Origenerator names
  each AI video's actions in his words, its image's, its own, then its
  checked boxes, and writes them into the gallery's file as `video.labels`.
  Origenerator's list lives on the desktop, out of the phone's reach, so
  there is one button for every label some record carries, in alphabetical
  order, and no second list. A video sits out while any of its labels is
  turned off; one with no labels always plays. The Seed loop holds a video's
  labels fixed, and reads the site's own word (`video.action`) only for a
  video with none, as Fun Time does.
- **What the repo cannot name lives in a git-ignored overlay.** The family's
  word for Genau's items is library vocabulary, so it ships in
  `WarmGun/content.local.json`, bundled at build time and never committed
  (`content.example.json` documents the shape). Without it the buttons fall
  back to the family's default word, so the install scripts refuse to build
  without it when the primary checkout has one.

## Playback

- **Small videos are fetched whole, big ones stream.** A video of 25 MB or
  less is downloaded into the on-device cache before it plays: most of the
  originals put `moov` after `mdat`, which would cost a tail round-trip
  before the first frame, and a whole 2 MB file is a second or two. A real
  scene runs to hundreds of megabytes and usually carries its index up
  front, so it streams straight off its link and is never planned for the
  cache.
- **The cache is keyed by file, not by position.** It lives in Application
  Support, which iOS does not empty under pressure, excluded from backups
  because the library is the backup, under a 2 GB least-recently-used cap.
- **A deep, two-sided prefetch window.** The playlist is known in advance,
  so the past is as fetchable as the future: twelve videos ahead and three
  back stay resident, fetched nearest first, two forward for every one
  back, three at a time, re-planned on every change and canceling what
  fell out of the window. A download that fails is tried again eight seconds
  later, whatever else is running: until 2026-12-28 the last one running to
  fail was never tried again, and a loop of three videos said "fetching" for
  good. A size that does not match the listing is not the
  video (travel wifi answers with captive portals) and never reaches the
  player.
- **Links are kept until they die.** `getfilelink` URLs expire; they are
  cached by file id (the trash gesture renames paths) until a minute before
  expiry, and a fetch refused on a link the cache believed in means
  "re-link and retry", never "the video is gone".
- **The player holds two videos**, the one on screen and the one coming
  after it, each in a player and a layer of its own. The coming one is
  prepared behind the one on screen, and takes its place in one step once it
  is downloaded, its first frame is ready to draw and its size is known
  (`VideoSwap`). Until 2026-12-29 one player was emptied and refilled in
  front of him. Until the swap the previous video plays on, starting over if
  it ends, under a loading wheel that turns in the middle of the screen,
  around the pause button when the controls are up; one sent to Trash, or
  left behind by a change of filters, leaves the screen at once. A tap on
  Trash or Lock meanwhile is about the video he sees.
- **A video that will not come, or a scene whose stream link will not come, is
  stepped past only on its third refusal**,
  and after five such skips in a row the run holds and keeps retrying: a
  dead network must not sprint it silently through the playlist. A video the
  player refuses outright leaves the disk and is skipped.
- **The video plays with its sound and mixes with other audio**, so it never
  pauses what else the phone is playing; the device's own volume buttons are
  its only volume control, with none in the app. Like any video app, it plays
  its sound even when the iPhone's ring/silent switch is set to silent.

## Gestures and the controls

- **Taps** fire at once: the left third of the screen is previous, the right
  third next, and the lowest third of the middle column is lock. Trash is
  only a small place at the top, just around its button, since it was hit in
  place of pause; the center runs from there down to lock, and brings up the
  controls. Two taps in the center pause and play. A tap beside trash does
  nothing. While the controls are shown on the phone, previous and next are
  only around their own buttons too, and a tap that misses every button puts
  the controls away; on the Mac, where moving the mouse shows the controls,
  they stay as wide as ever (the owner's rulings, 2026-12-29).
  A touch near the phone's edge can reach the app late, its start and its
  lift together, so a press is timed by the touch's own clock and its lift
  alone is enough to make it a tap; the phone's own gestures at the left and
  right edges wait for the app (2026-12-30).
- **Holding left or right plays fast**: a press of the left or right third,
  or of the left, right, A or D key, held 0.3 seconds plays the video at
  eight times its speed, doubling every two seconds held up to sixty-four
  times, backward on the left, with a pill at the top giving
  where it is and how long it runs ("4:20 / 12:15"). Letting go plays on at
  normal speed, or stays paused if it was paused, and is no previous or next.
  A hold that runs off the end ends the video as playing would; one that
  reaches the start waits there.
- **Two fingers apart zoom in on the spot between them**, up to eight times,
  and together zoom out, never below the whole video, with the Funestras'
  wheel arithmetic (`VideoZoom`). While zoomed, one finger dragging moves
  the video, stopping at its edges; a drag past the tap slop is no tap and
  no hold, and a press already playing fast goes on playing fast. The next
  video starts at full size and a repeating one keeps its zoom, as in Fun
  Time.
- **The controls appear over the video** at a center tap, or when a pointer
  moves, and go six seconds after the last touch. Top left, Videos and
  Genau's flicks each go in and out on their own, so both can play together
  (the owner's ruling, 2026-12-09, after they began as one choice like Fun
  Time's Kino and Genau); under them AI and Non-AI take either kind in and
  out; and only while Videos and Non-AI are lit, Clips and Full follow,
  since every AI video is short and its length sorts nothing. The flicks'
  button wears the overlay's `genau_flick_words`, the family's word for
  them. Shuffle, Latest and Favorites sit top right, Favorites against the
  right edge; the Loop control lower left; the action buttons lower right;
  the four gestures as buttons at the edges where their zones are; pause in
  the center, with the video's name under it, the one Origenerator shows for
  it (from `video_names_and_groups.json`; the file's name for a video with
  none there), and the Voice button above it. The login screen appears by
  itself when a login is needed, so the controls have no settings door.
- **Portrait and Landscape light on their own.** On the phone and the Mac
  alike, Portrait and Landscape buttons between Latest and Favorites, and the
  P and L keys, each light or unlight that geometry, as AI and Non-AI do, so
  either library or both play; turning the phone no longer picks one (the
  owner's ruling, 2026-12-09). Each change shows what now plays at the top:
  "Portrait", "Landscape" or "Portrait and Landscape". A Genau flick
  follows them like every other video (the owner's ruling, 2026-12-09).

## Voice

- **Fun Time's words, for what Warm Gun does.** `VoiceVocabulary` holds
  Fun Time's own phrases for next, previous, trash, lock and unlock (each
  with "video" after it too); pause, play, stop and relief omnipause; the
  action and seed loops and their end; "kino" and "genau" for Videos alone and
  the flicks alone, as Fun Time's modes; "lock
  action" and "filter" for the action on screen, and "no filter"; latest,
  shuffle, favorites on and off; clips only, full only, clips and full
  (which narrow the non-AI videos, as those buttons do);
  voice off; portrait only, landscape only, and portrait and landscape
  (as clips and full go). The Mac also hears quit, which the phone, which
  cannot quit, does not. Fun Time's words for the OSR2, VR, sound and its modes have nothing
  to act on here.
- **Every button answers to its own label**, said aloud: Videos and the
  flicks button (by the word it shows), AI, Non-AI, Clips, Full, All, "loop one" for 1,
  Action, Seed, Portrait and Landscape; Shuffle, Latest,
  Favorites and the action buttons answer to their labels too. A label
  that toggles its button toggles it by voice, Favorites and each action
  included, though Fun Time's "favorites on" and "favorites off" still set
  it outright (the owner's ruling, 2026-12-09).
- **The Voice button** sits above pause on the controls, lit while Warm Gun
  listens, and starts off at every launch. A tap there while the controls
  are hidden is a center tap like any other.
- **It answers as Fun Time does:** "Figuring out what you said..." when
  words start, then the command in white at the top unless the command
  shows a message of its own, or "unrecognized voice command: <words>".
  Words begun while paused act only for play, stop and quit, as Fun Time's
  OmniPause lets through; the rest say "ignored while paused: <words>".
- **A command lands on the video that was playing when he began saying
  it**, however long the words took to settle; if that video has left the
  run meanwhile, the command does nothing.
- **Apple's speech recognizer, on the device**, stands in for Fun Time's
  Vosk and Whisper, which have no iPhone build, behind Apple's voice
  processing, so the video's own sound is cancelled before it is heard. It stops while Warm Gun is
  off the screen and starts again on its return; it gives up with "Voice
  stopped — the speech recognizer isn't answering" after five failures in
  a row.

## Fidelity to the desktop satellite

From Fun Time's `fun_time/command_dispatch.py` and `fun_time/lock.py`:

- **Next and previous** step the playlist and wrap; previous is the list
  neighbor, not a history stack. Any navigation releases a lock.
- **Lock** toggles. Locking repeats the video, makes it a favorite and counts
  a `lock` event; unlocking moves on and never unfavorites. "Locked" shows
  for a moment, and nothing over the video goes on saying so (the owner's
  ruling, 2026-12-28); the Lock button is lit while it holds.
- **Trash** is the two-step demotion. A favorite only loses its star and
  the run moves on ("Unfavorited"). Anything else leaves the run, and its
  enhanced copy, and that copy's record where it has one, move from
  `enhanced` to the same folders under `trash` through the API's
  `renamefile` ("Sent to Trash"), to wait there to be reviewed while the
  original stays where it is, so a trash on the phone is a trash everywhere. It never deletes
  anything. For six seconds after a video is sent to Trash, the Trash button is
  Undo, and so are its place on the screen and its key: it plays the video
  again where it stood in the run, with the one it interrupts next, and no
  other video can be trashed there until the six seconds are up (the owner's
  ruling, 2026-12-30). Its arrow shows by itself while the controls are
  hidden (his ruling, the same day). Saying "trash" always trashes. Nothing moves in pCloud,
  goes to the journal or leaves the phone's downloads until the six seconds
  are up or the app steps aside, so an undo has nothing to put back; the wait
  is saved with the run, and an app that ended during it makes the move at its
  next launch. "Unfavorited" has no undo. One accepted divergence: `renamefile` replaces a same-named
  file where the desktop's `move_to_trash` walks `__dup1`, `__dup2`…,
  harmless because stems are unique library-wide. The last video marked
  trash leaves an empty run, which says so, rather than looping a video just
  rejected.
- **Auto-advance** plays a video once and rolls on; a lock holds it.
  A Genau flick instead loops, last frame to first as Genau draws it
  (`flick_renderer.display_index_for_phase`), at the pace of Fun Time's sine wave at its
  default speed of 50, one flick to a beat (`bpm_for_speed` and
  `beats_per_loop` in funestra), for now with no way to change it, and rolls
  on after Fun Time's default ten seconds on screen
  (`flick_advance.DEFAULT_INTERVAL_S`), counted on a clock of its own only
  while it plays, since the player's own progress calls slow down with the
  flick; a lock
  or the Loop control's 1 holds it as it holds a video.
- **The Loop control** has four stops: All, the whole run; 1, every video
  repeating until tapped (Warm Gun's own); and the desktop's group loops,
  Seed (the video's action done by its other subjects) and Action (its
  subject doing other actions), grouped as `video_names_and_groups.json`
  says, a file Origenerator writes beside the gallery's, keyed by each
  video's path from the library root and holding its `name`, its
  `action_group` and its `seed_group`: ids that mean nothing in themselves
  and are equal when videos belong together (the owner's ask, 2026-12-28:
  the grouping rule is funestra's, and the copy of it Warm Gun kept had
  missed a case). An id can change from one writing of the file to the next,
  so none is kept: a loop going when a new file arrives finds its group
  again from the video on screen. A relaunch during a group loop is still in
  it: which of the two was going is saved with the playlist, never which
  group, and the group is found the same way. A video with no group in the
  file, or not in it, is a group of one. A group holds only videos the
  catalog has, however long the record of one that left is kept. A group
  loop re-seats the playlist with the video on screen first, which never
  restarts; a group of one is no loop, so its stop is grayed out; nothing
  that arrives from pCloud ends a loop but the group shrinking to one, which
  says "Loop off"; and on the Mac E steps the four clockwise round the
  control, passing a group stop with nothing to loop. Fun Time's E walks
  three stops with no 1; the owner ruled on 2026-10-16 that these four are
  right and Fun Time's cycle is the one to change.
- **Ordering.** Shuffle is the desktop's watch-weighted Efraimidis–Spirakis
  shuffle with probabilistic inclusion; the weight is read, never computed:
  Evolver sums what Fun Time and Warm Gun each completed, skipped and locked,
  and the result reaches every video's record as `watch.weight`: stamped on
  a sidecar, or handed to the gallery for an AI video, which writes it into
  its file. One formula serves both apps. No weight
  weighs 1. Latest is newest first and carries no weighting, so a new
  arrival surfaces whatever its weight. A filter change keeps the
  video on screen when it survives; a filter
  that matches nothing says so on a blank screen.

## Shared state with the desktop

The desktop's `watch_stats.json` lives in the fun_time checkout on the PC,
outside pCloud, and prunes any path not on the writing machine, so Warm Gun
does not write it. It keeps its own favorites and trash marks and appends
every event to a journal, one JSON object per line: `{"t": unix seconds, "event":
"favorite|unfavorite|trash|lock|completion|skip", "path": "<catalog
path>"}`. The journal goes to `/WarmGun` in pCloud, outside the library,
whenever the app steps aside, and at a launch with lines still waiting;
uploads run one at a time, so the size recorded as uploaded is the size the
cloud holds. The phone writes `warm-gun-journal.jsonl` and the Mac
`warm-gun-journal-mac.jsonl`, since Evolver reads every `.jsonl` there.

The return leg arrives on the records. Evolver applies the journals'
favorites and unfavorites, through a cursor kept per journal file, to the
sidecars and, for the AI videos, to the gallery: a favorite is only the
`favorite: true` mark on a record. Every record also carries a `watch`
block. Warm Gun reads both: the weight is
all its shuffle draws on, and the flag joins its favorites, only ever adding, since
the flag is a snapshot from the last time the stage ran and would otherwise
undo a favorite made away from home; an unfavorite made here is held until
the desktop agrees. Each look for new videos lists the metadata mirror and fetches, one file
at a time, only the sidecars (and the gallery's file) written since the device kept them, saving every
hundred, so a look cut short resumes where it stopped. A `getzip` of a whole
branch came first; pCloud built it for minutes before its first byte, and
nothing was kept until all three branches arrived, so on the phone a refresh
had not finished since 2026-10-08.

## The Mac

The same target builds against the macOS SDK. Not Mac Catalyst and not
"Designed for iPhone": the first is a translation layer with its own
quirks, the second needs the Mac in the team's provisioning profile. A
native build is signed with the development certificate alone and runs in
the App Sandbox with a container of its own.

- **One program, one seam.** Every `#if` but `DEBUG` and every UIKit or
  AppKit import lives in `WarmGun/Platform.swift`; a coupling gate counts
  them anywhere else. The app above it asks one vocabulary — does the
  screen turn, hold the display awake, which journal file is mine, is the
  video in front — and never knows which machine answers.
- **The keyboard is the desktop's.** The arrows mean what they mean on the
  desktop satellite — left previous, right next, up trash, down lock, left
  and right held playing fast — and
  WASD is the same four for the other hand; E steps the Loop control; space
  and Esc pause and play; P and L light Portrait and Landscape.
- **Full screen on arrival.** The one window (a `Window` scene: no New
  Window, no second run on the one model) has no title bar and takes the
  whole screen the first time it becomes key after the player appears, once,
  so leaving full screen by hand sticks. A fresh install opens on the
  landscape library, the shape of the screen.
- **Stepping aside pauses the video.** A Mac app is never suspended, so
  the run would play on minimized, covered or on another Space and book
  completions nobody watched. Both machines keep one fact, `Presence` — on
  the phone "not in the background", on the Mac "active and a window
  visible" — and losing it pauses, flushes the state and uploads the
  journal; regaining it resumes, unless he had paused.
- **A debug Mac build is a different app**, `com.cmloegcmluin.warmgun.debug`,
  so a run against the stand-in server has a container, cache, settings and
  journal of its own and a fixture line can never reach the real account.

## Module boundaries

`WarmGunKit/` is pure Foundation and holds every decision that needs no device,
so each is tested headlessly. `AppModel` is the one `ObservableObject`: it owns
the state, asks the Kit and wires the rest; views hold no domain state, read the
model, post intents and never reach through it into its actors. No module shares
mutable state with another. `tools/gates.py` holds each of these at zero.
