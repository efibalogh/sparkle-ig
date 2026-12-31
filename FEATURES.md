# Sparkle Features

A complete catalog of Sparkle's options, grouped to mirror the in-app settings.

Most toggles take effect immediately. Options that rebuild Instagram UI are
marked **(restart)** and prompt for a relaunch when changed.

---

## Localization

- **Language** *(restart)*: Use the Translate button in the top-right of Sparkle Settings to open the language sheet. Sparkle ships English, Japanese, and Polish, plus a System Default row that follows Instagram first, then the device language, then English. Installing a language pack adds it to the same list, with how much of it is translated.
- The choice is device-wide, applies to every Instagram account after restart, and falls back to English when a language or individual string is unavailable.
- Sparkle-owned dates use the selected language's ordering, punctuation, and month names while retaining the device's 12/24-hour clock preference across Action Button menus, Gallery, Downloads, media details, logs, and diagnostics.
- Built-in collapsible Action Button section names follow the selected language. A section name explicitly customized by the user remains verbatim.
- **Add a Language**: Opens the list of published language packs, each installed with one tap and checked against the hash the list publishes before anything is written. Rows already installed stay listed, reading as installed or offering an update when a newer build exists. That screen's more menu holds the other ways in: **Import from Files** for `.zip` archives (several at once) and **Import from a Link** for a pasted `https` address.
- **Keep Languages Up to Date**: Refreshes the languages already installed when a new Sparkle release publishes newer packs, so the screens a release adds are translated instead of falling back to English. A pack is published as a release asset, so a release is the only thing that can change one: the check runs in the background after a Sparkle update rather than on a timer, which also keeps a pack and the build reading it in step. It only ever downloads languages already installed, and the row carries the date of the last successful check. A pack imported from a file is never replaced, and a failed check backs off for an hour rather than retrying on every launch.
- **Check for Updates**: Runs that same check on demand, for the case the version trigger cannot see: a pack rebuilt and republished under a release you already have. It reports when everything is already current. The row and the last-check date only appear while a downloaded pack is installed, since bundled languages and packs imported from a file have nothing to check against.
- **Report a Translation Issue**: Opens the translation issue form, with the language prefilled when Sparkle is running in an imported one.
- **Contribute a Translation**: Opens the translation guide, for correcting a language or starting a new one.
- **Export Strings**: The share button in the sheet's top bar. Shares a language's catalog as a `.zip`, picked from its menu. English is the file a new translation starts from; any shipped or installed language exports the file a correction to it starts from.
- Translation quality: Sparkle ships English and the languages a native speaker has reviewed, currently Japanese and Polish. The 23 community catalogs live in the repository as installable packs rather than in the app. They were machine translated and most have not been reviewed by native speakers, so some strings read unnaturally or describe a setting inaccurately. A language ships with Sparkle once a native speaker has reviewed it. A pack installed from the list is removed on its own once its language ships, so it never hides the reviewed catalog.

---

## General

### Behavior
- **Copy Text**: Long-press text fields across the app to copy them.
- **Copy Links Without Tracking**: Strips the username path and tracking parameters from copied links.
- **Hold Send to Copy Link**: Long-press the send/share button to copy the post link, including in the long video viewer. A story viewed inside a highlight copies the highlight's own link, which keeps working after the story expires.
- **Detect Links in Text** *(restart)*: Finds explicit `http://` and `https://` links in comments, post captions, and reel captions, colors them in Instagram's blue and makes them tappable. Nothing is requested from a link until you tap it. Off by default. Tapped links open per Open Links In below.
- **Open Links In**: Opens links that Instagram would load in its own browser (bios, captions, stories, messages, ads) in an in-app Safari view, the Safari app, or after asking each time, so Instagram's tracking scripts never load on the page. Instagram's `l.instagram.com` redirect and click-tracking parameters (`fbclid`, `igsh`, `utm_*`, ...) are removed before the link is contacted. Meta's own pages, sign-in flows, lead forms, and Instant Experience ads stay in Instagram's browser. Always Ask also offers Instagram's browser. Default keeps Instagram's browser; links tapped in post text open in the in-app Safari view under Default.

### Sharing
- **Hide Create Group Button**: Hides the create group button on the Instagram send/share sheet.
- **Confirm Create Group**: Confirmation alert before creating a group on Instagram send/share sheet.
- **Confirm Send**: Confirmation alert before sending a post.
- **Pin Recipients in Share Sheet**: Hold a person's photo or name in the share sheet to pin them to the top of the recipient list; hold again to unpin. Holding a group still opens Instagram's member preview, now with a **Pin to Top** / **Unpin** button under the members. Pinned recipients carry a small pin on their photo, hidden from screenshots and recordings when Hide UI on Capture is on, newest pin first. Pins are per account and only reorder recipients Instagram already lists in the sheet.

### Media Preview & Menu
- **Show Media Info**: Overlays the author and post date (including time for live previews) over the expanded photo preview. Tap the media to hide it together with the controls. (Photos only — video previews are left untouched so the scrubber and controls stay clear.)
- **Select Text in Photos**: Recognizes text in the expanded photo preview and floats two controls over it: a button that highlights the recognized text, and a **Copy All** capsule that copies the whole transcript. On iOS 26 both are real Liquid Glass, adapting to the photo behind them and springing under a press; on older versions they fall back to solid capsules that scale and lighten while held. The media info overlay steps aside while text is highlighted, so nothing sits on top of the controls. (Photos only. Requires iOS 16 or later on hardware VisionKit supports; the toggle is hidden elsewhere.)
- **Allow PiP for Videos**: Lets an expanded video keep playing in the system's floating Picture in Picture window, both from the player's own PiP button and automatically when you leave Instagram. Starting the window closes the preview for you, so you land back where you were with the video floating above it, and the window's restore button brings the same preview back with playback continuing. Closing the window instead finishes the dismissal the preview deferred. Off by default: the expanded viewer is Sparkle's own chrome, and a window that outlives it surprises most people. (Hidden on hardware without Picture in Picture support.)
- **Show Date in Menu**: Shows the exact date and time a post was made in the action button menu title.

### Recommendations
- **Ads**: Per-surface ad hiding: Feed, Stories, Reels, Explore, plus Reels shopping CTA. Ad filtering preserves native feed loading indicators, including on short or initially empty lists.
- **Meta AI**: Hide Meta AI in Direct, Explore & Search, Comments, Creation Tools, and global AI chrome. Creation Tools also removes the Meta AI effects button from the story camera's tools menu and the Restyle button from the editor shown after a capture. Hiding it in Explore & Search also restores the plain search glyph in the search bar (replacing the gen-AI search icon). Global AI chrome also removes the Meta AI destination from the share sheet's external share row.
- **Muse**: Hide Muse in the share sheet (the destination that pushes the other options out of view) and the Muse button next to the menu button on your profile. Not shown on Instagram 410, which has neither.
- **Suggested Users**: Hide suggested-user surfaces: Feed, Reels, Direct, Search, Profile, Activity, follow lists, and subscriptions.
  - **Hide Profile Suggestions**: Keeps suggested accounts closed on profiles, including after you follow someone, until you tap the suggestions button. With **Show Suggestions Button** (Profile) off, the button is removed as well.

### Comments
- **Swipe to Close Comments** + **Swipe Direction**: Adds a horizontal swipe-to-dismiss gesture to comment sheets. The swipe drives Instagram's own sheet dismissal, so it follows your finger, dims the background and snaps back or closes exactly like a vertical drag. The swipe can start over a comment's like and reply buttons. **Close Fully from Expanded** (on by default) closes an expanded sheet completely instead of shrinking it to half height.
- **Comment Menu Actions**: Adds opt-in comment text copying, plus Photos/Share/Gallery/clipboard actions and link copying for both GIF and photo comments (GIF gets a Giphy link, photo gets a direct image download link). Gallery saves use a dedicated `Comments` source.
- **Show GIF Title**: Long-press a GIF comment and its menu resolves the GIF's real name and the channel that uploaded it, with a tap to copy the name. Off by default, because each lookup asks giphy.com about that one GIF; nothing is requested until you open the menu, and results are cached for the session.
- **Confirm Comment Like**.
- **Hide Comment Shopping**: Removes commerce carousels in comment threads.
- **Hide Gifts Button**: Removes the Gifts shortcut from the comment composer and lets the input use the freed space.
- **Hide Emoji Bar**: Removes the row of quick-reaction emojis above the comment composer.
- **Upload Photos from Gallery**: Long-press the composer's photo button to attach an image from your Sparkle Gallery (a normal tap still opens Instagram's photo picker).
- Comment options apply everywhere comments appear (feed, reels, etc.).

### Storage
- **Clear Cache**: Clears temporary caches now (shows current cache size). The confirmation notification reports how much was freed.
- **Auto Clear Cache**: Automatic clearing checked whenever Instagram becomes active: `Never`, `Always`, `Daily`, `Weekly`, `Monthly`.

### App
- **App Icon**: Choose an alternate icon from those exposed by the installed Instagram bundle. The chosen icon stays put: Instagram's launch-time reset of subscription icons (Throwback, Ricky, ...) is blocked.
- **Open Menu Icon**: Choose the glyph shown on every action button whose default tap action is **Open Menu**. A single global choice (not per-surface), picked from the same unified icon picker used everywhere else. Defaults to the Sparkle action glyph.
- **Disable App Haptics**: Turns off in-app haptics and vibrations.
- **Keep Other Audio Playing**: Stops Instagram from pausing music or podcasts from other apps when it opens. Unmuting a video still takes over audio as usual. On by default. **(restart)**

### Accounts
- **Per-Account Settings**:
  - Gives each logged-in Instagram account its own Sparkle preferences. A newly seen account inherits your current settings until you change something. Switching accounts in-app applies the right set immediately. **(restart)**
  - Some settings stay shared across accounts. **How It Works** opens a sheet listing them by settings page.

---

## Interface

### Notifications
How Sparkle's notifications look, and one banner and haptic setting per group of notifications. See **Notifications** below.

### Tab Bar
One page for the whole tab bar, with a live preview of the bar you are building: its tabs, what holding each tab opens, and how the bar is drawn. Every change is staged and committed together with one Apply action. The restart prompt only appears when something that needs it changed; hold shortcuts alone apply right away.

#### Tabs
- The preview draws the bar you actually have. Where the system tab bar stands as a column on the trailing edge (as on a foldable iPhone), it shows that column: the status area, the slot the Feed Header Button docks into, and the tab platter with its selection lens. In regular width it adds the Activity and Create tabs Instagram puts on the system bar there, marked as added by Instagram; Activity follows the Feed tab. The column preview takes the window's shape, portrait when folded and landscape when open, so it reads as a miniature of the screen. Everywhere else the preview is the bottom bar. **(restart)**
- **Default**: Instagram picks the order; you can still hide tabs and choose where the app opens.
- **Custom**: drag the handles to arrange Feed, Reels/Saved, Messages, Explore, and Profile in any order.
- **Classic**: Instagram's legacy layout, with Messages in the feed header and Create back as a tab. Messages is not listed in this layout: it is the header link there, reachable by tapping it or by swiping, so there is no tab to hide. Not offered on foldable iPhones, folded or unfolded; a Classic setting carried over there behaves as Default. With the System Tab Bar on a regular iPhone it works as usual.
- Tap any tab to show or hide it, and drag its handle to move it. The last visible tab cannot be hidden.
- **Saved** is its own entry in the list (on the system tab bar too), and it is offered in the **Custom layout only**: Default and Classic are Instagram's own arrangements, which it changes between releases. Instagram has no Saved surface of its own, so Saved borrows the slot of a hidden tab: turn one of the five Instagram tabs off and Saved can be switched on, then dragged anywhere in the bar. That keeps the bar at five tabs maximum. The whole tab bar setup is shared by every account on the device.

#### Long-Press Shortcuts
- One row per tab on the bar (Saved included, Classic's Messages header link excluded), each with what holding that tab opens. Works on Instagram's own bar and on the system tab bar. Shared by every account on the device. No restart.
- **Instagram Default** keeps Instagram's own hold, such as switching accounts on Profile or search on Explore. **None** turns the hold off.
- **Sparkle screens**: Gallery, Profile Analyzer, Deleted Messages, Downloads, Saved Instants, Sparkle Settings.
- **Instagram screens**: Saved, opened on top of the tab you are on.
- **Open Clipboard Link** and **Open Clipboard Link or Username**: open a copied Instagram link from any tab. Post and reel links open on their own page with the same native single-post push as the Gallery, instead of landing in the main feed. Story and highlight links (`instagram.com/stories/...`, `instagram.com/s/...`) open the story viewer directly, on the linked story when the link names one; a story older than 24 hours opens the account's profile and looks for it in the highlights. The second one also opens a copied username, with or without the `@`, as a profile. On Search (its default), a clipboard with nothing to open, or a username with no account, opens Instagram's search as usual. On any other tab, a notice says there was nothing to open.
- Out of the box, Home opens Sparkle Settings, the Messages slot (Create in Classic) opens the Gallery and Search opens the clipboard link. The old Quick Settings Access, Quick Gallery Access, Open Clipboard Link and Open Clipboard Username settings carry over.
- With Disable All on (or in safe mode) only a hold set to Sparkle Settings keeps working, so the way back in is never lost. Disable All also puts the tab bar back to Instagram's, so if the tab holding Settings (or Saved) is no longer on the bar, the first tab shown takes the Settings hold. If no tab opens Settings, the section says so: holding the menu button at the top of your profile still does.

#### Behavior
- **Launch Tab**: open Instagram on any visible destination. Left on Default, a custom layout opens on its first tab instead of always landing on Feed.
- **Swipe Between Tabs**: follow Instagram, force on, or force off. Unavailable whenever the system tab bar is in use (System Tab Bar, or a foldable where Instagram uses it by itself), which has no swipe between tabs.

#### Appearance
- **System Tab Bar**: Replaces Instagram's own tab bar with the real iOS tab bar (`UITabBarController`) that Instagram builds for foldable iPhones. Instagram picks its tabs and checks they fit the system bar; if they don't, it keeps its own bar. Tab hiding and order, the hold shortcuts and the Explore hold (search and the clipboard shortcuts) all carry over. Swiping between tabs is not available on the system bar, Tab Bar Behavior does not apply to it, and it always draws its own glass, so Liquid Glass Off (Interface > Appearance) does not change it. Where Instagram already uses the system bar by itself (foldables), this whole section and the Swipe Between Tabs row are left off the page, since nothing in them applies. Shown on Instagram versions that include the system bar (451 and later). **(restart)**
- **Tab Bar Behavior**: Controls how the floating Liquid Glass tab bar behaves while scrolling. Greyed out while the system tab bar is in use. **(restart)**
- **Pill-Shaped Tab Bar** *(iOS 18 and lower, in place of System Tab Bar)*: Forces the iOS 26-style floating pill tab bar on or off. **(restart)** Until you flip it, Instagram decides. Shape only, no glass material on this device. The glass *material* is iOS 26+ only, but the floating pill *shape* comes from Instagram's tab bar experiment gates, which work on any iOS.

#### Single Tab Mode
- Always listed and greyed out until it applies.
- **Hide Tab Bar** takes the bar away once the configuration leaves a single tab, for a clean single-surface interface. It is offered only where Sparkle Settings stays reachable without the tab bar: with **Messages** (long-press the new message button) or with **Feed** while the **Feed Header Button** is on. Any other single tab keeps the bar, so you cannot hide your way out of Sparkle.
- **Messages Header Button** adds the Sparkle shortcut to the left of the Messages navigation bar, for when Messages is the tab that is left.
- Leaving the page keeps your changes staged instead of prompting: come back and they are still there, with Apply waiting. **Discard Changes** puts everything back to the configuration in use, and **Reset to Instagram Default** stages the stock layout and holds, and the behavior and appearance rows the page shows. Neither writes anything until you apply.

### Appearance
- **App Font**: Replaces Instagram's typeface with a font you import. **(restart)**
  - Import `.otf`, `.ttf`, or `.ttc` files with the **+** button. A specimen card at the top shows the selected font at a readable size across Regular, Medium, and Bold, so a family missing a real bold is obvious before you commit to it; each row below is set in its own typeface. Files live inside Sparkle, so uninstalling takes them with it.
  - The replacement covers both Instagram's own text and UIKit's, so the app, its alerts and keyboard, and Sparkle's own screens all follow. Only the *face* is replaced and never the size, so Dynamic Type and any text Instagram sizes specially keep working.
  - Left alone on purpose: Instagram's logo, the story text tool's fonts, and column-aligned numerals (timers, view counts), which would break or misalign if swapped.
  - A font family is matched per weight, so bold text stays bold if the family ships a bold face, and falls back to the nearest weight it does ship. Italic requests fall back to the upright face when there is no italic.
  - Restart to apply everywhere: text already on screen keeps the font it was built with. Deleting the last file of the font in use falls back to the default.
  - Shared by every account on the device, since fonts are resolved before Instagram knows which account is signed in.
- **OLED Dark Mode**: Makes Instagram's dark mode pure black. **(restart)**
  - Backgrounds and sheets (comments, sharing, the map) become pure black. A few elements, such as message bubbles, search fields, and image placeholders, stay a neutral dark gray a shade lighter than the background, so they remain visible.
  - Only applies while Instagram is in dark mode; light mode is untouched.
  - On iOS 26 and later, Liquid Glass (the tab bar, glass buttons) gets a dark gray tint so it stays visible against the black background.
  - The keyboard keeps the system's look: iOS draws it outside Instagram, so it can't be recolored.
  - Shared by every account on the device, since colors are created before Instagram knows which account is signed in.
- **Black Glass**: Keeps Liquid Glass pure black like the background instead. Shown only while OLED Dark Mode is on, on iOS 26 and later. It does not reach the system tab bar, which keeps its own glass; the page says so while that bar is in use. **(restart)**
- **Liquid Glass** *(iOS 26+)*: **Default**, **On** or **Off**. Default leaves it to Instagram's own rollout for the account; On or Off forces Instagram's native Liquid Glass UI that way and sticks even if Instagram later changes the rollout. **(restart)** Forcing it pins every part of Instagram's rollout to the same state, so the look no longer varies between launches: on gives glass navigation buttons, glass profile tabs and the blurred header background; off turns all of that off, along with the floating tab bar and the glass on navigation buttons on Sparkle's own screens.
- **Scroll Edge Effect** *(iOS 26+)*: How content meets the top bar as you scroll. **Off** lets Instagram disable UIKit's edge effect, as it does by default, **Default** follows iOS (soft on iOS 26, hard on iOS 27), **Soft** forces the progressive blur, and **Hard** forces the solid edge with a dividing line, shown only while content is scrolled under the bar. Bottom toolbars and the tab bar keep the iOS effect. While the edge is soft or off, the media preview's "x of n" counter sits in a glass bubble so it stays readable over bright media. Styles apply live; switching to Off needs a restart. Replaces the Progressive Blur toggle (on becomes Soft). Requires iOS 26 (relies on `UIScrollEdgeEffect`).

### Capture
- **Hide UI on Capture**: Redacts Sparkle overlay buttons and labels (action button, seen/mentions buttons, poll vote-count badges, etc.) from screenshots, screen recordings, and mirroring.

---

## Feed

### Action Button
- **Feed Action Button**: Adds an action button to feed posts.
- **Default Tap Action** + **Configure Actions**: Single tap runs the chosen action; long-press opens the full, user-editable menu (sections).
- **Bulk**: On posts that support it (carousels with multiple downloadable items) the menu shows a **Bulk · N** section (N = carousel item count) with **Download All**, **Copy All**, and **Select Media**. Bulk is an ordinary section in **Configure Actions**: drag to reorder it, rename it, change its icon, or toggle collapsible, just like any other section. Its destinations are derived from your single-item action config (enabling/disabling or reordering a Download/Copy action carries straight into Bulk), so there is no separate bulk menu to configure. The section is resolved when the menu opens, so it appears reliably even on the first item of a story/reel. **Select Media** opens a grid picker to hand-pick a subset (tap to toggle, with a Select All/None control), then runs the chosen destination on just those items. Available from the action button and the **More** menu at the top right of the full-screen media preview; from the preview, bulk saves follow the same photo quality, **Always Ask** sheet and 4K lookup as the action button.
- **Single-element submenus inline**: Any section or submenu (built-in or custom: Download All, Copy All, Copy Info, etc.) that resolves to a single action is shown inline instead of as a one-item collapsible submenu.
- **Section icons**: Picking a section or submenu icon (including Bulk) opens the unified icon picker: a single searchable grid of the installed Instagram bundle's icons. There is no separate "shortcuts" row: your current icon is resolved and highlighted directly in the list. The same picker powers the App Icon and Open Menu Icon choosers.

### Header Shortcut
- **Feed Header Button** **(restart)**: Adds a Sparkle button to the home feed header, to the left of the notifications heart. In the classic tab layout (create button moved to the bottom bar) it docks on the far left instead, and it scrolls/fades away with Instagram's own header buttons. Where Instagram moves its create and notifications buttons into the side column (as on a foldable iPhone), the button follows them there as its own glass circle under their group, so it hides from captures as a whole.
- **Default Tap Action**: Tap runs the chosen action — **Open Menu** (default, button shows the Sparkle glyph) or jump straight to one destination (button mirrors that destination's icon). A long-press always opens the menu.
- **Destinations**: A sub-page to pick which screens the button can open: **Gallery**, **Profile Analyzer**, **Deleted Messages**, **Downloads**, **Saved Instants**, **Sparkle Settings**, and Instagram's **Saved**. It is the same list the tab hold shortcuts use. Enable one for a direct tap or several to choose from the long-press menu. Changes apply when you return to the feed (no restart).

### Layout
- **Main Feed**: `For You` or `Following`. Following mode forces the chronological feed, keeps pagination and cold starts on that source, and removes the For You picker entry. **(restart)**
- **Disable App Icon Gesture**: Stops the feed header logo long-press from opening Instagram's app icon picker (Sparkle has its own under Settings).
- **Hide Stories Tray**, **Hide Entire Feed**, **Hide Suggested Posts**, **Hide Suggested Accounts**, **Hide Suggested Reels**, **Hide Suggested Threads**.
- **Hide Meta Promotions**: Removes Meta's promotions for its own products from the feed, such as Meta Verified offers and suggested Facebook pages.
- **Hide Repost Button**: Removes the repost button from posts. **(restart)**

### Metrics
- **Hide Like / Comment / Repost / Reshare Count** under feed posts.

### Media
- **Long Press to Expand**: Long-press feed media to open the expanded viewer.
- **Disable Video Autoplay**: Prevents feed videos from auto-playing. **(restart)**
- **Start Expanded Videos Muted**: Expanded videos open muted.
- **Resume Expanded Videos**: Videos expanded from a feed post or a reel continue from where they were playing, and the post picks up where the viewer stopped after closing. On by default.

### Refresh
- **Disable Home Tab Refresh**: No refresh when re-tapping the Home tab.
- **Disable Background Refresh**: Prevents background feed refresh.

### Confirmation
- **Confirm Like**, **Confirm Double Tap**, **Confirm Repost**, **Confirm Posting Comment**.
- **Confirm Feed Refresh**: Asks before the feed refreshes from a pull down, a Home tab re-tap or a status bar tap. A tap scrolls up first and shows the refresh spinner while it asks, like a pull; cancelling stops the spinner and leaves the feed at the top. With **Disable Home Tab Refresh** on, taps only scroll up and never refresh, so only pulls ask.

---

## Stories

### Action Button
- **Stories Action Button**, **Default Tap Action**, **Configure Actions**: As with feed; placed above the bottom story bar.
- **Copy Story Link**: Copies the story's web link, including on stories where Instagram hides its own share button (such as Close Friends stories). It is the same link a Gallery save records: the story link, or the highlight link when the story is opened from a highlight. The link opens for anyone who can already see the story. Found in the menu's Copy section, and available as the default tap action.

### Seen Receipts
- **Manually Mark Seen**: *Off* (default) keeps normal seen receipts. *On Tap* suppresses automatic seen receipts and adds an eye button that marks the current story seen, together with that person's earlier stories, so the owner sees you on every story up to there. *Toggle* also suppresses them, but the eye button switches normal seen receipts on or off for every story: turning them on marks the story on screen and crosses out the eye, and they turn off again when you leave stories or restart Instagram. Users on the Excluded Users list keep normal seen receipts in both modes.
- **Keep Seen Locally**: watched stories turn grey and move to the end of the tray like normal, without sending a seen receipt. You can still mark them seen with the eye button. Disabled while Manually Mark Seen is Off.
- **Seen Locally**: lists the people whose stories you've seen locally on the current account, with how many stories each. Swipe someone away, or use the trash button to clear everyone, so their stories appear unseen again. It stays available after Keep Seen Locally is switched off.
- **Included / Excluded Users**: Two separate per-account lists, selected by Manually Mark Seen: when Off, the *Included Users* list (only those users get the eye button / require manual seen); in On Tap or Toggle, the *Excluded Users* list (those users keep normal automatic seen). Each list is independent and stored per account. Manageable from the eye button, long-press, or the list.
- **Mark Seen on Like**, **Mark Seen on Reply**: disabled while Manually Mark Seen is Off.

### Playback
- **Story Audio Button**: Adds an animated speaker button above the bottom Story bar for Story media with playable audio. Tap it to mute or unmute Story playback without changing Feed or Reels audio. It distinguishes playing, muted, and zero system volume; at zero volume, tapping gives selection feedback and animates the icon without changing playback or device volume.
- **Playback Controls Button**: Adds a button beside the Story Audio Button on video stories. Tap it for a floating playback panel: step the speed from 0.5x to 2x or tap the speed for presets and the Keep Speed For choice, scrub with elapsed and remaining time, skip back or forward 5 seconds, and pause or resume the story; at the end of a story (with auto-advance off) the play button replays it. While a story plays at another speed, the button shows that speed instead of its icon. The panel uses Liquid Glass on iOS 26 and Instagram's own colors otherwise. Instagram's hold-to-fast-forward still works and returns to your chosen speed when released.
- **Keep Speed For**: `This Video`, `This Session` (until you close the story viewer), or `Always`. The same choice is in the panel's speed menu.

### Hide
- **Hide Audio Unavailable Toast**: Hides Instagram's message when a Story's audio cannot be played in your region. The unavailable audio remains muted.
- **Hide Story Midcards**: Removes the "Join a trending" / "Add Yours" promo cards from the stories tray.
- **Hide Recent Highlights**: Removes resurfaced highlights, the stories Instagram serves once you have watched every unseen story. They are dropped in three places, because the story tray, tapping forward and swiping sideways each read a different list: from the tray, so they no longer appear as rings; from the viewer's own reel list, so tapping forward past the last story no longer walks into them; and from the viewer's data store, so swiping to the next person does not reach them either. Opening a highlight yourself from a profile is unaffected.
- **Hide Suggested Accounts**: Removes the accounts Instagram suggests you follow, which it adds to the story tray as rings with a follow badge when there are few stories to show. They are dropped from the same three places as resurfaced highlights, so tapping forward or swiping past the last story does not reach them either.

### Story Navigation
- **Stop Auto Advance**: Prevents auto-advancing to the next story.
- **Advance on Eye Button / Story Like / Story Reply**: Advances after the respective mark-seen action. Advance on Eye Button is disabled while Manually Mark Seen is set to Toggle.

### Confirmations
- **Confirm Like**, **Confirm Quick Reaction**, **Confirm Sticker Interaction**.
- **Confirm Mark as Seen**: Asks before the eye button marks a story as seen (and advances, if enabled). In Toggle mode, asks only when turning receipts on.

### Instagram Plus (not available in v410.1.0)
- **Unlock Story Preview**: Unlocks the Instagram Plus "Story Preview" — long-pressing a story shows the real preview (photo, video, auto-advance) instead of the blurred upgrade upsell, without appearing on the viewer list. It also works for accounts Instagram offers no upsell to, where a long-press would otherwise open the old action sheet or do nothing. Also removes the "Try Instagram Plus" row from the long-press menu. Works from the feed story tray, feed posts and reels, profiles, comments, search, activity, and DMs (chats list and chat header). Instagram's own report of which stories you previewed, and the matching analytics event, are not sent.
- **Hide Viewer List Plus Button**: Hides the Instagram Plus button in your story's viewer list.

### Creation
- **Allow Videos in Photo Sticker**: Allows selecting video files in addition to photos when using the native photo sticker in Stories.
- **Show Gallery Upload Button**: Adds a direct **Sparkle Gallery** button in the photo sticker picker to attach media saved in Sparkle as stickers.
- **Use Detailed Color Picker**: Long-press the eyedropper for finer text-color control.

### Story Tools
- **Search Viewer List**: Adds a search button to your own story's viewer list. Tapping it fetches the complete viewer list and opens a sheet where you can search by username or name; use a native top-bar menu to filter by who you follow, who you do not follow, people who do not follow you, or starred viewers; and star viewers for persistent quick lookup. Starred viewers follow the per-account setting scope. A fully Sparkle-native alternative to the Instagram Plus viewer search.
- **Show Story Mentions**: Adds a mentions button listing mentioned users. Each account appears once no matter how many mention stickers point at it, and the story's own author is left out of the list. Tapping a user opens their real profile over the story viewer instead of closing it, so swiping back or tapping the back button returns you straight to the story. The follow button beside each account is Instagram's own control, showing Follow, Following, Requested, or Follow back.
- **Mention Count Badge**: Shows the number of unique mentioned accounts on the story mentions button. Requires Show Story Mentions. The badge is redacted along with the button when Hide UI on Capture is on.
- **Hold to Copy Username**: Long-press an account in the mentions list to copy its username. Requires Show Story Mentions.
- **Show Poll Vote Counts**: Shows vote counts next to poll options.

---

## Reels

### Action Button
- **Reels Action Button**, **Default Tap Action**, **Configure Actions**.
- **Also Show on Long Videos**: Also adds the button to Instagram's long video viewer in portrait, next to Save. It uses the same actions as Reels, and saved videos are filed under Reels in the Gallery. On by default. Not available in v410.1.0, which has no long video viewer.

### Behavior
- **Tap Controls**: `Default`, `Pause/Play`, or `Mute/Unmute`.
- **Hold to Pause**: Holding a reel pauses it, as it used to, instead of opening the playback menu Instagram is rolling out to some accounts. Holding the sides still plays at 2x.
- **Playback Controls**: Long press a reel's more button for the same floating playback panel as Stories: speed from 0.5x to 2x, scrubbing, 5 second skips, and pause/play. While a reel plays at another speed, the speed is shown above the action button; tap it to reopen the panel. After pausing from the panel, tapping the reel resumes it. Video reels only. In the long video viewer, long press the more button in the top bar, in portrait or landscape; a speed other than 1x is shown beside the top bar buttons.
- **Keep Speed For**: `This Video`, `This Session` (until you leave Reels), or `Always`.
- **Auto Scroll**: `Default`, `On`, or `Off`. Starts Instagram's reels auto scroll in that state every launch; the toggle in Reels still works for the rest of the session. **Disable Scrolling Reels** forces it off. `On` pauses **Stop Looping Reels**. Rows that are overridden are greyed out, and their saved values are kept. Only works on accounts where Instagram has rolled out auto scroll; Instagram decides this per account on its servers.
- **Stop Looping Reels**: Reels stop on their last frame instead of looping, with Instagram's play button shown. Tap play, or scroll back to the reel, to watch it again from the start. The play button needs tap to pause; with tap set to mute the reel just stops. Other videos keep looping.
- **Start Reels Muted**: Reels start without sound until you unmute them, in the Reels tab and in reels opened from Feed or elsewhere. **(restart)**
- **Resume Expanded Videos**: Reels opened expanded from the action button continue from where they were playing, and the reel picks up where the viewer stopped after closing (on Instagram 410 the reel starts over instead). Shared with the Feed row of the same name. On by default.
- **Disable Reels Tab Refresh**: No refresh when re-tapping the Reels tab.

### Limits
Opens on its own page. While a lock is active, the row that opens it shows what is left.
- **Disable Scrolling Reels**: Blocks scrolling to the next reel, along with pull to refresh and re-tapping the Reels tab to load new ones. Instagram's reels-style home feed is left scrollable. **(restart)**
- **Commitment Lock**: Makes **Disable Scrolling Reels** hard to turn off. Offered when you switch the setting on, and available on its own row afterwards. Locking takes a slide from one end of the button to the other, so a stray tap cannot do it. Conditions add up, and turning the setting off needs all of them:
  - **Timed**: 24 hours, 7 days, 30 days or a custom length up to 365 days. When it runs out the setting stays on as a normal switch. Time is counted on a clock the date settings cannot move; restarting the device can make the lock run a little longer, never shorter.
  - **Passcode**: a separate passcode, meant to be set and kept by a friend. Face ID and Touch ID do not replace it, wrong tries add a growing wait, and it cannot be recovered.
  - **24 Hour Wait**: turning the setting off takes effect 24 hours later and can be cancelled until then.
  - **Permanent**: only deleting and reinstalling the app ends it.
  - A lock can be extended or made stricter, never loosened. New changes can be undone until you leave the Limits page or restart Instagram.
  - While locked the switch is greyed out and the section footer shows what is left. Disable All, safe mode, Reset All Settings, imports and edited preference files do not lift it. Removing Sparkle or installing Instagram without it does; signing with a different team can, and builds with FLEX can delete it.
- **Prevent Doom Scrolling** + **Doom Scrolling Limit**: Caps the number of reels that load in the main Reels feed (1–100). Profile reels are unaffected.
- **Hide Reels Tab**: Opens the Tab Bar page, where the Reels tab can be hidden (swiping between tabs skips it too).

### Layout
- **Hide Reels Header**, **Hide Repost Button** **(restart)**, **Hide Suggested Accounts**.
- **Hide Viewer Comment Bar**: Removes the bottom "Add a comment..." field from the Reels viewer, reclaiming vertical space for captions on shorter displays. **(restart)**
- **Hide Visual Search Button**: Removes the visual search (find similar products) button from the reels action column. Applies to reels as they load.
- **Hide Social Context**: Removes the activity line under reel captions (liked by, followed by, reposted by, tagged by and similar). Takes effect without a restart.
- **Show Repost Date**: Tap the bubble showing who reposted a reel to see when they reposted it, on its own line under their name. Shows the time for today and the date for older reposts.

### Metrics
- **Hide Like / Comment / Repost / Reshare / Save Count**.

### Confirmation
- **Confirm Like**, **Confirm Double Tap**, **Confirm Reel Refresh**, **Confirm Repost**. Like, double tap and repost also apply in the long video viewer.

---

## Messages

### Action Button
- **Messages Action Button**, **Default Tap Action**, **Configure Actions**: For visual messages.
- **Also Show on Chat Media**: Extends the action button to the full-screen viewer for permanent chat media — camera-roll photos and videos opened from a thread or the chat's shared-media grid. Replaces Instagram's native Save button, so media can be downloaded to Photos, the Sparkle Gallery, copied, shared, etc. Chat videos honor the **Download Video Quality** setting: when set to *Always Ask* the quality picker offers the video's full DASH ladder, same as feed/reels. Requires the Messages Action Button toggle.

### Messaging
- **Chat Preview (not available in v410.1.0)**: long-pressing a chat shows Sparkle's own preview of it, which never marks messages as seen, instead of Instagram Plus's blurred upgrade upsell, and hides the preview upsell menu entry. It is built by Sparkle and does not depend on Instagram Plus, so it works on every account. Follows the current account's setting without a restart; turning it off restores native preview behavior.
- **Preview Size (not available in v410.1.0)**: how tall the chat preview in the inbox long-press menu is: Small (30% of the screen height), Medium (45%) or Large (62%, the default). Shown while Chat Preview is on.
- **Scroll Preview (not available in v410.1.0)**: drag up or down on the chat preview to read earlier messages without opening the chat. Older messages load as you near the top, a page at a time, as they do in the open chat, with a spinner at the top while a page is on its way. Scrolling goes through a transparent layer over the preview, so messages in it are never liked or played by a touch. Tapping the preview after scrolling opens the chat at the message you stopped at instead of the newest one. Every drag that starts on the preview stays with the preview; dragging the menu itself still works from outside it. Shown while Chat Preview is on.
- **Load Older Messages (not available in v410.1.0)**: on by default. Scrolling up through the preview fetches the next older page of messages from Instagram, the same request the open chat makes. Turn it off to keep the preview offline: it then shows only the messages already on your device. Shown while Scroll Preview is on.
- **Manually Mark Seen**: adds an eye button to mark chats seen. Any seen receipt that tries to leave for a covered chat without going through Sparkle (the eye button or Mark Seen On) is dropped, and a notification says so.
- **Mark Seen On**: one page for the automatic seen triggers, **Message Send**, **Reply**, **Reaction** and **Typing**, each explained in its own footer. Disabled unless Manually Mark Seen is on.
- **Seen Button Position**: choose whether the eye button sits in the top nav bar or as a bubble above the composer. In the nav bar it has its own glass circle beside the call buttons (the name makes room for it); where the call buttons move into the side column (as on a foldable iPhone), it joins them there as the last button, under whatever Instagram puts in the column (a business account's label button, for one), and leaves with the chat. The composer bubble sits within thumb reach and hides while you type; it can be dragged aside to peek underneath and snaps back when you scroll. Disabled unless Manually Mark Seen is on.
- **Included / Excluded Chats**: two separate per-account lists (Included when off, Excluded when on), same model as stories.
- **Keep Seen Locally**: chats you open stop showing as unread on this device, without sending a seen receipt. The eye button stays crossed out until you send one. Disabled unless Manually Mark Seen is on.
- **Seen Locally**: lists the chats you've read only on this device, with a count on the row. Swipe a chat away, or use the trash button, to make it unread again. Receipts you already sent are not affected. It stays available after Keep Seen Locally is turned off.

### Hidden Chats
Its own page, reached from a single row on the Messages topic that shows how many chats are currently hidden (nothing while the lock is armed).

- **Hide Chats**: Master switch. Chats you hide are removed from the inbox list. Long-press a chat in the inbox and choose **Hide Chat** from the Sparkle section at the top of the menu; hiding and unhiding both ask for confirmation first, and long-press the inbox title to bring the hidden ones back. Works for group chats as well as 1:1s. Hidden chats are matched by thread id and, as a fallback, by their exact participant set, so a chat stays hidden when Instagram gives the same conversation a new thread id (accepting a request, recreating a group).
- **Hide Again**: When a reveal ends. *Leaving the Inbox* (default) re-hides as soon as you navigate away, though opening a chat from the revealed list does not count as leaving; *App Backgrounded* keeps them visible until Instagram goes to the background; *Manually* keeps them visible until you long-press the title again. A reveal is never persisted, so a relaunch always starts hidden.
- **Mute Notifications**: Mutes hidden chats on Instagram itself, so no push and no vibration arrives for them. Instagram's own mute sheet holds three independent states; Sparkle sets the two that stop a device waking up, **Mute messages** and **Mute calls**. It leaves **Hide message previews** alone, since that only empties the banner and still delivers the push. Instagram's own sheet will not show **Mute calls** as on even though the mute is in force: the sheet reads a newer field than the one the mute writes. The same switch also suppresses the haptic Instagram plays when a message lands while you are looking at the inbox, which is local feedback rather than a push and so survives any account-level mute. On by default. Hiding a chat mutes it and unhiding lifts the mute again, unless the chat was already muted before you hid it, in which case Sparkle leaves your own mute alone. Toggling the switch applies to chats that were already hidden. In-app banners are dropped locally as well, which covers the moment before the server mute takes effect.
- **Exclude From Badge**: Unread messages in hidden chats do not count toward the messages badge. On by default. The subtracted count comes from the last inbox render, so it is accurate once the inbox has been opened.
- **Hidden Chats**: A per-account list of every hidden chat with avatars and names. The plus button hides a chat by username without going to the inbox first, and works only for 1:1 threads you already have. Swipe a row to unhide. This is also the recovery path if a future Instagram build moves the inbox title the reveal gesture attaches to.
- **Require Authentication**: Puts revealing hidden chats behind Face ID, Touch ID, or a passcode. Biometrics are tried first and the passcode keypad is the fallback; cancelling leaves the chats hidden. The passcode is stored in its own keychain record, separate from the gallery and settings passcodes, and it is device wide rather than per account. Concealing the chats again never asks, and the reveal re-locks whenever it ends. The Hidden Chats list answers to the same lock: opening its settings row asks first and only pushes the list once it clears, and the row hides its count while the lock is armed.
- **Change Hidden Chats Passcode**: Replaces the passcode after verifying the current one.
- **Hide From Share Sheet**: Hidden chats are also kept out of the recipients Instagram suggests when you share a post or start a new message. The "Send to" sheet, the new message composer and the recents list Direct search shows before you type anything are all filtered, and only while they are at rest: typing a search hands the full list back, so a hidden chat is still reachable by name and nothing becomes un-shareable. On by default, and separately switchable. A revealed inbox is not filtered here either. Long-press the group facepile button beside the search field to reveal the hidden chats in the sheet you are looking at; that reveal is its own, so it never leaves the inbox unhidden behind you, it answers to the same lock, and it belongs to the sheet it was granted in: dismissing that sheet, opening another, or leaving the app all end it. The press only takes over the button where it has something to reveal, so lifting your finger opens the reveal rather than the group composer there, and the button behaves exactly like Instagram's everywhere else.
- Hiding only affects the inbox list and the share sheet's resting list. Hidden chats still appear in DM search and in message requests, so a hidden chat is never unreachable.

### Activity Notifications
- **Activity Notifications**: Master switch. Notifies you when a tracked user comes online, goes offline, starts typing, or reads a message you sent. An in-app pill while Instagram is open, a system notification while it is backgrounded.
- **Online / Offline / Typing / Read**: Pick which events notify you. Online and Read are on by default. Activity events use the neutral info pill style. Typing fires when a tracked user starts typing in any chat they share with you, once per burst rather than on every keystroke pause. Read fires only when that user's seen cursor advances across one of your outgoing messages. Typing and Read include the group name in both the pill and system notification when the event came from a group chat. Hiding or muting someone silences all four events for them: a hidden chat, a chat muted in Instagram, or a muted 1:1 with that user each hold back online, offline, typing and read, including their activity in group chats. A tracked user stays tracked; only the notifications are held back, and only while the chat stays hidden or muted.
- **Notify Outside the App**: Sends a system notification when Instagram is not in front, so typing and read receipts that happen while you are elsewhere still reach you. Tapping one opens the chat, switching accounts first if it belongs to another one, and opening the chat clears it. On by default. While you are in the app the in-app pill is used instead, so nothing is filed twice. Instagram only tracks who is online while it is open, so online and offline are always reported as a pill inside the app.
- **Tracked Users**: Only users on this list are tracked. The list is always isolated by Instagram account, even when Sparkle's general Per-Account Settings option is off. Add users from the list or with **Track Activity** in a 1:1 chat. Rules are per user, so the same tracked person can generate typing and read events from a group chat too.
- **Activity Diagnostics**: Shows a live ONLINE, OFFLINE, or NO DATA result for each tracked user, the last activity age when available, and proof that the accurate-status scheduler and grace hooks were installed and exercised. Refresh rereads Instagram's store; Clear resets Sparkle's transition memory and cooldowns without deleting Instagram's live presence data.
- **Accurate Active Status**: Drops the grace period Instagram keeps someone marked as active for and shortens its native presence refresh, so the native green dot turns off when they actually leave rather than minutes later. Independent of the notification switches: it changes Instagram's own UI whether or not anybody is tracked. Changes apply immediately, including after switching accounts. The grace period is not exposed on 410.1.0, where only the shorter refresh applies.
- **Refresh Interval**: How often activity is refreshed while Accurate Active Status is on, from 10 to 300 seconds (default 20). Shorter is quicker to update and uses more battery. Changing it retimes Instagram's running presence scheduler immediately.
- Activity only arrives while Instagram is running. Backgrounding it keeps events coming for as long as iOS leaves the app alive, and they stop entirely once it is suspended; there is no background keepalive. Instagram also only reports activity for people it shares presence with. Repeated reports in the same direction are rate limited per user, but an online event never suppresses the following offline event, or vice versa.

### Deleted Messages
- **Keep Deleted Messages**: Preserves remotely-unsent messages in the chat, marked with an undo-circle indicator.
- **Log Deleted Messages**: Records normalized message snapshots before removal, then reconciles unsends after cold launches or later cache refreshes.
- **Log Removed Reactions**: Records removed reactions.
- **Respect Seen Chat List**: Skips log capture, ephemeral-media staging, and unsent notifications for chats in your manual-seen include/exclude list. Keep Deleted Messages preservation remains independent.
- **Deleted Messages Log**: Browsable log of preserved messages. 1:1 chats are grouped by sender; group chats collapse into a single entry titled with the real group name (resolved from IG's thread metadata: the custom name, or participant names for untitled groups). Group rows show the group's custom photo when set (else a group glyph), and group detail labels each unsent message with its sender.
- **Media Recovery Cache**: Pre-caches view-once/view-twice photos and videos, GIFs, and stickers until manually cleared from the Deleted Messages storage page. Media for messages that were never unsent is excluded from exports; clearing it retains lightweight metadata for best-effort fallback downloads. If an older or failed capture has no local copy, its log entry becomes a compact unavailable-media bubble instead of opening an expired CDN URL.
- **Refresh Profile Pictures**: Avatars self-heal: expired CDN URLs are silently re-resolved from Instagram, so reopening the log restores missing pictures. The log and sender-detail ⋯ menus force-refresh them all, and individual placeholders can be tapped to retry. Profile pictures are a shared cache managed under **Data & Settings › Storage**.
- **Confirm Inbox Refresh**: Confirmation before pull-to-refresh in the inbox, which would reload threads and drop preserved messages.

### Interface
- **Last Active**: Shows the exact time someone was last active in the chat header ("Active at 1:15 AM") instead of a relative label ("Active 2h ago"). Only reformats the presence Instagram already shows — no extra tracking — and leaves the live "Active now" window untouched. Choose **Off**, **Smart** (time alone for today, "yesterday", then the date for older days), or **Date & Time** (always shows both). A timestamp longer than the header scrolls the way Instagram scrolls a long group-chat subtitle.
- **Hide Typing Status**: Suppresses your typing indicator.
- **Hide Reels Blend Button**, **Hide Audio Call Button**, **Hide Video Call Button**, **Hide Flag Button**, **No Suggested Chats**.

### Visual Messages
- **Manually Mark Seen** + **Advance After Manual Seen**.
- **Stop Auto Advance**: Keeps the current visual message on screen instead of auto-advancing when it ends.
- **Disable View-Once Limitations**: Treats view-once messages as normal visual messages.
- **Disable Screenshot Detection**: Allows screen capture of visual messages.

### Vanish Mode
- **Disable Swipe-Up Gesture**: Disables the gesture that enables vanish mode.
- **Disable Screenshot Detection**: Allows screen capture while vanish mode is active.

### Notes & Location
- **Hide Notes Tray**: Removes the notes tray from the top of the inbox. On accounts where Instagram shows a row of tiles there instead (your note, stories, map), the whole row is removed.
- **Download Notes Audio**: Long-press a note in the tray to add a "Save audio" row to its menu (Save Audio to Files, Share Audio, Save Audio to Gallery, Play Audio, or Copy Audio Download URL). Only appears on notes that carry audio. **(restart)**
- **Copy Note Text**: Long-press a note to add a "Copy text" row to its menu. Only appears on text notes. **(restart)**
- _Note actions are not supported on IG 410.1.0 (yet)._
- **Pause Other Audio for Music Notes**: When a note with a song starts playing, music or podcasts from other apps pause so the two don't play over each other. The other audio stays paused while you swipe between notes and comes back once you leave them. On by default.
- **Hide Friends Map**: Removes the Friends Map entry from the inbox, both from the notes tray and from the row of tiles some accounts get instead.
- **Fake Location**: Opens the page below.

### Fake Location
- **Use Fake Location**: Instagram sees the chosen location instead of where you are, so friends see it on the Friends Map. Instagram's other location features use it too, such as location stickers and nearby places. Only Instagram's own location stack is changed; Apple Maps, other apps, and the map picker's blue dot keep the real position. Instagram still needs location access, since it only uploads a location it believes it has. Turning it on, turning it off, and changing the place each ask the Friends Map to upload straight away rather than at Instagram's next scheduled update, and recentre an open map. Per account. Switching it on with no place set opens the picker first.
- **Choose Location**: The place Instagram sees. Pick it on a map by panning under a fixed pin, or search for a place. The address is looked up as the map settles, and the coordinates are always shown beside it. The current-location button above the address card jumps back to where you really are.
- **Show Button on Map**: Adds a button below Instagram's own buttons on the Friends Map, drawn to match them, with an icon that turns blue while the fake location is on. Its menu switches the fake location on or off, opens the picker, and opens these settings; a **Saved Places** submenu applies a saved place or saves the current one. Hidden from screenshots and recordings with Hide UI on Capture. Off by default.
- **Saved Places**: **Add Place** picks a new one on the map, and **Save Current Location** keeps the active place. The saved places are listed below them: tap one to use it (this also turns the fake location on), or swipe left to rename or delete it. Saved places are shared by every account; the active place and the switch are per account.

### Audio
- **Download Audio Messages**: Adds an "Audio Actions" row to a voice message's menu that expands in place into Save Audio to Files, Share Audio, Save Audio to Gallery, Play Audio, and Copy Audio Download URL. **(restart)**
- **Upload Audio Messages**: Adds an "Upload Audio" row to the composer plus (+) menu that expands into Photos, Gallery, and Files, then converts the clip you pick to M4A and sends it as a voice message. **(restart)**
- **Trim Before Sending**: When uploading an audio message, offer to trim the audio in the trim editor before it's sent (Send now, or Trim & Send).
- _Where an Instagram build cannot nest menu rows, both rows fall back to listing the same actions in a sheet._

### Media
- **Send Photo from Gallery**: Adds a "Send Photo" option to the composer plus (+) menu that sends a photo from the Sparkle Gallery into the chat. **(restart)**
- **Show GIF Title**: Long-press a GIF or sticker message for its name and the channel that uploaded it, then tap to copy the name. Direct stores no name for a GIF, so the row reads "Looking up GIF title" for a moment and fills itself in when Giphy answers; afterwards that GIF resolves instantly for the rest of the session. Off by default, and nothing is requested until you open a GIF's menu. **(restart)**

### Confirmation
- **Confirm Audio Call**, **Confirm Video Call**, **Confirm Double Tap**, **Confirm Reactions**, **Confirm Reel Send to Chat** (the quick Send to Chat/Group button in a shared reel viewer), **Confirm Voice Messages**, **Confirm Follow Requests**, **Confirm Vanish Mode**, **Confirm Changing Theme**.

---

## Instants

### Inbox
- **Hide Instants in Inbox**: Removes the Instants stack from the top of the Direct inbox, the same result as Instagram's own *Hide Instants in inbox* setting, which Instagram only offers to some accounts. On accounts where Instagram shows a row of tiles at the top of the inbox instead, the Instants tile is removed from it. Takes effect live: a stack already on screen is removed when the inbox next lays it out. Instants on profiles and in the camera are unaffected. While it is on, every other setting on this page is locked: values are kept, but they can't be changed until it is turned off.

### Action Button
- **Instants Action Button**, **Default Tap Action**, **Configure Actions**: Actions resolve the currently visible Instant with its author, posted date, and full-resolution media. Bulk actions retain every Instant encountered during the current viewer session until it closes, including ones already tapped past.
- **Toggle Instant Auto-Save**: Adds or removes the author of the Instant on screen from the Instants auto-save list, mirroring the equivalent story and chat actions. Shown only while *Auto-Save Instants* is on and the author can be read. See *Downloads › Auto-Save › Instants*.
- **Toggle Instant Seen Marking**: *Start / Stop Marking Instants Seen* for the author of the Instant on screen, by adding or removing them from the Manually Mark Seen users list (Excluded Users with the switch on, Included Users with it off). Shown whenever the author can be read, including while Manually Mark Seen is off, so it can be used to add the first Included User. The eye button updates for the Instant on screen straight away.

### Privacy
- **Allow Screenshots**: Bypasses screenshot/screen-recording detection in the Instants viewer.

### Seen Receipts
- **Manually Mark Seen**: Stops Instants from being marked seen as you watch them, so they stay in your tray, and adds an eye button to the viewer that marks the Instant on screen as seen. Each one is held out of Instagram's local seen state as it is consumed, the tray is refreshed when the viewer closes, and held Instants are never synced to the server as seen, so a refresh does not clear them either. Instants still expire on Instagram's own schedule.
- **Advance on Eye Button**: Moves to the next Instant after the eye button marks one as seen, the same as tapping it. Disabled while Manually Mark Seen is off and no users are selected.
- **Excluded / Included Users**: Two lists, chosen by the Manually Mark Seen switch, the same way Stories works. With the switch on, *Excluded Users* keep Instagram's normal seen behavior. With it off, only *Included Users* have their Instants held unseen. While only some users are held, Instagram's seen sync still runs and the held Instants are filtered out of it, so everyone else's Instants are marked seen normally.

### Creation
- **Disable Instants Creation**: Hard-blocks the Instant shutter (photo and video); the shutter is darkened and capture is blocked. Received Instants still work.
- **Skip Camera After Instants**: Skips the camera page Instagram opens after viewing the last Instant.
- **Disable Camera Control**: Stops the hardware Camera Control button from taking an Instant (iPhone 16, 17 and 18 lines with the button, including iPhone Air and iPhone Duo). Only available on devices that have Camera Control.
- **Camera View Button**: Adds one Sparkle button to the Instants camera view, in the slot the action button uses in the viewer, wearing the glyph set by **Open Menu Icon** in General settings. Its menu has three groups: upload a photo or video from **Photos / Gallery / Files** (see below); **Browse Saved Instants**; and **Instants Settings**.
- **Upload a photo**: The picked photo opens in the Sparkle photo editor in locked-square mode, so you frame it exactly as it will be sent. Tap the shutter to send it.
- **Upload a video**: The picked video opens in the trim editor, capped at the 6 second Instant length and pre-framed to the square, so it is ready to send without opening the crop editor (open it to reframe). Press and hold the shutter to record it, exactly as you would a live Instant: the clip plays into the camera from its first frame the moment you hold, and holds still on that frame until then, so the take always starts at the beginning of the clip rather than mid-playback.
- **Browse Saved Instants**: Lists everyone you have saved Instants from, with a count per user. Picking one navigates to the Gallery filtered to that user's Instants (across folders), titled with their username and with a back chevron to the list; filter and search are dropped there, since the screen already is the filter. Behind the Gallery lock when one is set.

### Confirmation
- **Confirm Instant Videos**: Finishes recording first, then asks before Instagram sends the video. Confirm sends the completed clip and returns to a fresh camera feed; cancel discards the send and rearms the camera, preserving injected media for another try. This works only with video Instants; photo Instants are not supported. While enabled, the hardware Camera Control button is disabled because its video path cannot be confirmed safely.
- **Confirm Instant Reaction**: Asks before an Instant reaction is sent.

---

## Explore

### Grid
- **Hide Explore Posts Grid**: Hides the suggested-post grid on Explore. This follows the active account when **Per-Account Settings** is enabled.
- **Hide Trending Searches** *(restart)*: Hides the trending searches shown under the search bar on Explore.
- **Square Grid**: Shows Explore grid tiles as squares instead of the taller 3:4 layout. Long-form videos keep their two-column width and become one square row high, so the tile beside them lines up. Reopen Explore to apply.
- **Default Feed**: The feed Explore opens in: **For You** (Instagram's default), **Not Personalized**, or **Remember Last**. Not Personalized and Remember Last also keep Instagram from switching back to For You after ten minutes away. Applies only where Instagram offers Not Personalized.
- **Disable Video Autoplay**: Videos in the Explore grid stay still instead of playing as they scroll into view, in both For You and Not Personalized. Tiles keep their cover; opening one plays it as usual. Separate from the Feed setting, and applies without a restart.
  - **Show Carousel Badge**: Shown while Disable Video Autoplay is on. Marks carousel posts with a small icon in the corner, so they stand apart from single photos. On by default, and hidden from screenshots and recordings when Hide UI on Capture is on.

### Explore Tab
- **Tap While on Explore**: What tapping the Explore tab does while Explore is already showing. **Default** scrolls to the top and refreshes the grid, as Instagram does. **Scroll to Top** never refreshes. **Open Search** goes straight to search. **Scroll, Then Search** scrolls to the top first if you are further down, and opens search once you are at the top. A post or profile opened from Explore stays put: the tap goes back to Explore as usual. Pair the search choices with **Hide Explore Posts Grid** to use Explore just for search.
- **Open Search From Other Tabs**: Tapping Explore from another tab opens search straight away instead of the grid.
- **Show Keyboard**: Brings up the keyboard when a tap on the Explore tab opens search, ready to type. Turn it off to open search with the keyboard down and browse your recent searches first. Available while either of the above can open search.

### Refresh
- **Confirm Explore Refresh**: Asks before the Explore grid refreshes from a pull, or from a tap on the Explore tab under Default. A tap scrolls up first and shows the refresh spinner while it asks, like a pull; cancelling stops the spinner and leaves the grid at the top.

### Search
- **Hide Recent Searches** *(restart)*: Hides existing recent searches and stops search bars from saving new queries.
- **Pin People in Search**: Hold a person in search to pin or unpin them. Pinned people get their own **Pinned** section above your recent searches, with no limit and a pin count in its title, and are left out of Recent so nobody appears twice. Pinned people show their story ring like any other row; Sparkle checks for new stories when search opens, so a ring can take a moment to appear. Opening a pinned person no longer leaves an extra keyword entry for them in Recent, and isn't added to Instagram's search history. Pins are kept by Sparkle, so they survive Instagram trimming, syncing or clearing its history. Tap **Reorder** on the section, then hold and drag to change the order. Tap the **Pinned** header to fold the section away and tap again to open it; the choice is remembered. Per account.
- **Restore Account Search**: Shows people as normal account results instead of popular searches (keyword rows named after the person that open a results page first). One tap opens the profile again, and Recent lists each person once instead of adding a keyword entry beside them. Keyword suggestions for topics, hashtags and places stay.
- **Hide Suggestions**: Search shows only accounts and hashtags while you type, without suggested searches such as places or topics. Per account.

---

## Profile

### Action Button
- **Profile Action Button** + **Default Tap Action**: `None`, `Copy Info`, `View Picture`, `Share Picture`, `Save to Gallery`, or `Profile Settings`. Sits in the profile nav bar just left of Instagram's own buttons (More/Follow/notify), tracking them as they morph and collapse on scroll; on your own profile it is omitted. Where the profile's buttons move into the side column (as on a foldable iPhone), it sits there as its own glass circle under the More button, followed or not. On iOS 26 it grows a matching Liquid Glass bubble that fades in with scroll, and long usernames truncate so they never run under it.
- **Copy Info Default**: What Copy Info copies: `ID`, `Username`, `Name`, `Bio`, or `Profile Link`.

### Profile Picture
- **Long Press to Expand**: Long-press the profile picture on a profile page to open it expanded. With **Unlock Story Preview** on, long-pressing a profile picture that has a story ring shows the story preview instead, and its **View profile picture** row opens the expanded photo.

### Highlights
- **Reorder Highlights**: Turns on Instagram's drag-to-reorder for the highlights on your own profile: hold a highlight, then drag it to a new spot, and Instagram saves the order. Instagram is rolling this out gradually; this turns it on for your account. Reopen your profile to apply. On Instagram versions without the feature (such as 410) the switch is unavailable.

### Tabs
- **Square Grid**: Shows thumbnails on the posts and tagged grids as squares instead of the taller 3:4 layout, and uses a square icon for the grid tab. Reopen a profile to apply.
- **Posts Tab Filter**: Off, All or Posts Only. Adds a menu to the posts tab for hiding reels from a profile's posts. The option sets what each profile opens with. Open the menu from the chevron, or tap the posts tab again once its tabs are at the top.
- **Reels Tab Sort**: Default, On or Off for the menu on the Reels tab that sorts a profile's reels by most viewed. Instagram turns it on and off for an account over time; On keeps it on and Off removes it on every profile. Default leaves Instagram's choice. Profiles the server marks ineligible get no chevron even when On. Reopen a profile to apply.
- **Jump to Just Watched Reel**: When you open a profile from a reel, its Reels tab shows Instagram's own Just Watched button, which jumps to that reel even if it's an old one. Instagram is rolling this out gradually; this turns it on for your account. If Instagram already gives your account the button, its own faster version is used and the setting says so. Otherwise Sparkle loads further down the grid until it reaches the reel, so an old one on a busy profile takes a few seconds; tap again to cancel. The button stays hidden for deleted or archived reels, and while the reel is already on screen. Not available on 410. Reopen a profile to apply.
- **Saved Tab**: Adds your saved collections as a tab at the end of your own profile's tab strip, using Instagram's own Saved page (header collapse and pull to refresh included). Refresh your profile to apply.

### Indicators
- **Exact Follower Count**: Shows the full follower count in the profile header, using your device's number format.
- **Following Indicator**: Shows whether the profile follows you back, under their stats. Choose **Off**, **Icon**, **Text**, or **Icon & Text**.
- **Colorful Indicator**: Turn on to use the colored green/red instead of the native gray.
- **Hide Notes Bubble**: Removes the notes thought-bubble over the profile picture.
- **Hide Threads Button**: Removes the Threads switch button from the profile header, including from the side column on a foldable iPhone.
- **Show Suggestions Button**: Adds the suggested accounts button to every profile, your own included, even where Instagram leaves it out. On by default. Off keeps Instagram's default, unless **Hide Profile Suggestions** is on, in which case the button is removed from every profile.

### Confirmation
- **Confirm Follow**, **Confirm Unfollow**.

---

## Gallery

Sparkle's built-in media library: a private, on-device gallery with folders,
metadata, search, and an optional passcode/biometric lock. Media saved through
the action buttons or media preview lands here. Gallery data, deleted-message
logs, and Profile Analyzer data live locally under `Documents/Sparkle/`.

### Home
- **Open Gallery**: Opens the Gallery. Its subtitle shows the file count and total size; the row shows a padlock while the passcode lock is set.
- The tab long-press that opens the Gallery is set in Interface > Tab Bar.
- **Auto-Save**: Shows which surfaces save to the Gallery on their own (Stories, Messages, Instants), **Off** when none do, or **To Photos** when auto-save goes to the Photos app instead. Opens the Downloads > Auto-Save page, where each surface is set up.
- **Import Media**: Opens the importer (see Importing), importing to the Gallery root.
- **Back Up Gallery**: Opens Data > Backup & Transfer > Export with only the Gallery checked; settings and other data can still be added before exporting.
- **Gallery Settings**: The settings below. The gear inside the Gallery opens the same page.

### Browsing
- **Show Favorites at Top**: Pins favorites within the current sort/folder.
- **Show Files From Subfolders**: Lists everything in one grid/list instead of only the current folder's own files, so the Gallery root shows all your media without opening a single folder. Folders stay in the chip bar and still narrow the list to their own subtree, and each item shows the folder it lives in. Searching **All Folders** works as before.
- **Grid density**: Pinch the grid to switch between 2 / 3 / 5 columns (persisted).
- **Folder chips**: Subfolders appear as a horizontally-scrolling chip strip above the media.
- **Source & username overlays**: Grid items can show the source-type icon and `@username` (toggleable; username shows at lower densities). Video/audio items show a duration label.
- **Grid / list view** and **sort / filter** controls in the bottom toolbar.
- **Two-finger selection drag**: In list view, drag down (or up) with two fingers to start selecting and sweep across rows, the same gesture the Files app uses. Starting the drag on an item that is already selected unselects everything it passes over instead. Selection mode opens on the first row the drag touches, and a drag that ends up selecting nothing leaves it again.
- **Picker sheets**: Anywhere Sparkle asks you to choose saved media — Direct uploads, the comment composer, Instants, story stickers — you get the same browser as the Gallery itself: folder chips with item counts, grid/list toggle, pinch density, sort, filter, and search with a **This Folder** / **All Folders** scope. Folders open in place with a back button rather than stacking sheets, and your scroll position is restored when you come back out. An empty sheet explains itself rather than showing a bare grid. Picking an item whose file has since gone missing reports it instead of failing silently. Multi-select pickers show the running count on the **Add** button.
- **Item actions**: Each item's menu can **Open Story / Reel / Post** (the label and link match the saved source: posts and reels open on their own page over the Gallery, so you return straight to where you were when done, and the `instagram.com/p/...` or `instagram.com/reel/...` permalink is kept as a fallback; stories and highlights open the account's profile over the Gallery and then the story viewer on top of it, starting on the saved story; a story saved from a highlight remembers the highlight, so it still opens after the story itself has expired, and a story posted more than a day ago is looked up in the account's highlights and relinked to the one that holds it; one found in no highlight is not searched for again for a week; audio saved from an audio page offers **Open Audio Page**, which opens its `instagram.com/reels/audio/...` page over the Gallery) and **Open Profile** (opens the real profile over the Gallery the same way; older items saved without an account attached are looked up once and remembered, so every later open is instant), plus **Save to Photos** (photos and videos; also in the multi-select toolbar, and the file keeps its name in Photos, unlike the share sheet's Save Image), favorite, rename, move, share, **Trim** (videos and audio), **Edit** (photos: see Editing), and delete. **Edit Details** also lists the item's original link (post, reel, story, highlight or audio page) when there is one; tapping it copies the link. A story known to be in a highlight (saved from one, or relinked to one) is labelled **Highlights** and carries the highlight icon in the grid; it still filters as a story.
- **Select Text in Photos**: Static image previews get the same text recognition and floating controls as the media preview (see Media Preview & Menu), following the same toggle. Animated GIF/WebP previews and unsupported iOS versions skip analysis.

### Trimming
- **Trim editor**: Trim a video down to a clip, a single still frame, or **audio only**, with a filmstrip scrubber and draggable in/out handles. The modes (**Trim Video**, **Frame Only**, **Audio Only**) sit in the bottom toolbar, the selected one in blue, and the title names it; switching crossfades the picture and controls into the new mode. Tap the video (or the audio artwork, which dims while paused) to play or pause; the filmstrip keeps the full width. Drag inside the selection to scrub the playhead. While a handle moves, its exact time shows above it; the arrows beside the time readout step whatever you dragged last by one frame, and a pinch zooms the filmstrip or waveform in on part of the clip. On iPhone Duo the controls move into the side column. Reachable from a Gallery video or audio's **Trim** menu action, the **media preview** bottom toolbar (videos and audio), and the **Trim & Save** action button (see below). Picking **Audio Only** on a video switches the editor into the audio trimmer (waveform + artwork) and exports the selected range as an M4A, discarding the picture: if you don't touch the scrubber it saves the whole audio; the chip is hidden for silent videos. Trimming an audio file (or expanded audio) opens the same waveform editor directly. Frame-accurate re-encode via the FFmpeg pipeline honoring your **Download Encoding** settings (codec/CRF/bitrate/preset/resolution; falls back to AVFoundation); single-frame extraction is exported as HEIC/JPEG, turning a "photo + song" video into a real photo; audio exports as native AAC. Rendering runs in the background behind a progress pill: the app stays usable.
- **Crop (in the trim editor)**: A **Crop** button in the trim editor's bottom toolbar, beside the modes, replaces the trim editor's view with a framing editor over a preview of the trimmed clip (it opens paused on the first kept frame; tap the picture to play or pause, and it loops only the trimmed range): pan/zoom to frame, drag any corner or side of the crop box, straighten with the ruler (up to ±45°, double tap it to reset), rotate ±90°, flip horizontally, pick a crop aspect, or **Reset** everything. The aspect chips and the straighten ruler share one row, swapped by one toolbar button that shows the other tool (straighten while the chips are up, aspect ratio while the ruler is) and morphs between the two. **Edit Frame** opens the photo editor in place the same way, and both return to the trim editor when you confirm or go back (their close button becomes a back arrow). Leaving any editor with unsaved changes asks before discarding them. Confirming re-frames the trim editor's own preview to exactly what will be rendered, so the result is visible before you commit. The crop is applied in the same encode pass as the trim, never a second re-encode, and resolution limits from your **Download Encoding** settings measure the cropped picture rather than the original. The button keeps its place in every mode, so the toolbar never shifts: in **Frame Only** it is **Edit Frame**, which opens the photo editor on the chosen frame (the edit locks that frame until you tap **Revert Edit**, and waits there if you switch modes), and in **Audio Only**, which has no picture, it is disabled. Either button turns blue while its edit is applied.
- **Scrubber**: Drag the in/out handles to set the clip, drag inside the selection to slide the whole selection along the video, and tap anywhere to move the playhead. Handles keep their position under your finger instead of jumping to it. Dragging up or down away from the filmstrip slows the movement to a half, a quarter, then a tenth, with a haptic tick at each step, so you can land on an exact moment; where a maximum clip length applies, the filmstrip shows a zoomed window of the timeline that you pan by dragging outside the selection, rather than squeezing the whole video into one screen width.
- **Ask to Replace Original**: When trimming or editing a Gallery item, ask whether to replace the original in place or save a copy. Off always saves a copy and keeps the original.

### Editing
- **Photo editor**: Crop (drag any corner or side of the box), pan/zoom, straighten (up to ±45°, with a grid while you adjust), rotate (±90°), and horizontal flip for photos, with a selectable crop aspect and **Reset**. The aspect chips and the straighten ruler share one row, swapped by one toolbar button that shows the other tool. That button, rotate, flip and Reset sit in the bottom toolbar, which moves into the side column on iPhone Duo; on a wide or short screen the aspect and straighten controls sit beside the photo. Reachable from: the **media preview** bottom toolbar's **Edit** button (Gallery photos *and* any expanded Instagram photo); a Gallery photo's **Edit** menu action; and the **Edit & Save** action button (see below). For a Gallery photo, saving honors **Ask to Replace Original** (replace in place or save a copy); for an expanded Instagram photo it follows **Photo Quality** like Edit & Save, then offers a Done menu of destinations (**Photos / Gallery / Share / Copy**). The same editor powers Instants photo-upload positioning in a locked-square mode. *(Note: editing an animated GIF flattens it to a still image.)*
- **Trim & Save (action button)**: An opt-in, video-only action you can add to any action-button menu via the customizer (works on feed-inline reels too). It sources the video at your configured **download video quality** (progressive "ready-to-play" or merged DASH; prompts when set to "always ask"), opens the trim editor, then offers a Done menu of destinations (**Photos / Gallery / Share / Copy**; when the output is audio, **Save to Files** replaces Photos). DASH-quality trims download the streams and merge + cut in one pass, encoding only the selected window.
- **Edit & Save (action button)**: The photo counterpart to Trim & Save: an opt-in, image-only action for any action-button menu. It fetches the photo at your **Photo Quality** setting (asking first when that is **Always Ask**), opens the editor, then offers a Done menu of destinations (**Photos / Gallery / Share / Copy**).

### Importing
- **Import Media**: Bring media into the Gallery from the Files app — images, GIFs, videos, and audio — with full editable metadata. Picked files land in a queue you can review before committing: each row previews the file (tap the thumbnail for a full-screen preview) and opens a details form to set its **display name**, **username**, **source**, **date**, and, under **Advanced**, the user/media IDs, shortcode, permalink, pixel size, and duration. **Paste link to autofill** fills the form from a copied Instagram link. A **Shared details** row applies the same values to every queued file that you haven't edited individually, so a batch from one account only needs filling in once. Files are imported into the Gallery folder you opened Gallery Settings from, or the Gallery root from the Gallery home page.
- **Queue persistence**: The queue survives leaving the screen and app relaunches — picked files are staged on disk, so a half-filled batch is never lost. Entries are cleared as they import, or via swipe / **Clear Queue**.
- **Regram Media Vault import**: Coming from Regram? Pick a Media Vault export or a full backup (`Regram-MediaVault-….zip` / `Regram-Backup-….zip`), or an older export folder, `MediaVault.zip` or `Regram-Data.zip`, and Sparkle reads the vault's database directly, enqueueing every file with its metadata already filled in: source, username, dates, dimensions, favorites and folders (smart folders included, filled by their rules), mapped onto Sparkle's own sources and folders. Password-protected exports ask for the password you chose in Regram. Everything stays editable before import. (ZIP64 archives, which is what macOS and the Files app produce, are supported.)

### Gallery Settings
- **Pinch to Zoom**: Enables grid density pinching.
- **Show Source & Username**: Toggles the grid overlays above.
- **Show Media Info**: Overlays the username, source, and saved/posted dates on the expanded photo preview. Tap the media to hide it along with the controls. (Photos only.)
- **This Account Only**: Scopes the Gallery to media saved while logged into the current account (plus older unassigned files); enabling it offers to claim existing unassigned files for the current account. Each saved file is tagged with the account that saved it; reassign a file to another logged-in account from its **Edit Details → Account** row (e.g. to stash media into a different account's Gallery). Non-destructive: turn it off to see everything.
- **Hidden Sources**: Hides selected sources, from Gallery browsing and Gallery picker sheets without deleting files or excluding them from maintenance and duplicate tracking.
- **Enable Passcode Lock** + **Change Passcode**: 4–6 digit passcode with Face ID / Touch ID unlock. Hashes are stored in the keychain (PBKDF2-HMAC-SHA256). Enforced globally when opening the Gallery itself and all gallery picker sheets (e.g., when uploading media in Direct Messages or Instants).
- **Import Media**: Opens the importer (see Importing above) — from Files, or a Regram Media Vault export.
- **Storage**: Total / image / video / audio counts and total size.
- **Delete Files**: Bulk-delete tooling: by everything, by type (images/videos/thumbnails), by source (feed/stories/reels/DMs/profile pictures), or by user.

---

## Downloads

Tapping **Downloads** opens the download manager directly. A gear button in the
top bar opens **Downloads Settings** (below). Settings remain searchable from
the main settings search.

- **Downloads**: Action-based download manager with chip filters for All, Active, Queued, Failed, and Recent. Each row represents the user action, not an internal transport task. Multi-item actions expand inline, failed items can be retried individually, Gallery and Photos saves open their matching destination, and single-file results preview locally when applicable. Supports cancellation, destructive-action confirmations, clearing history without deleting saved media, and best-effort retry for reconstructable actions. With **Per-Account Settings** on, the history and **Clear Finished** action are scoped to the current account (each download keeps the account that started it); the limit and max-concurrent settings stay global.
- **Global Queue Pill**: Parallel and queued download work shares one aggregate Downloads pill instead of spawning one pill per item or separate queue-finished toasts.

### Auto-Save
Saves media automatically as you view it, with no tap. Available for **Stories**, **Messages** (view-once), and **Instants**. The destination, quality, and feedback settings below are shared by every surface; each surface page holds only its own enable switch, filter mode, and list. Media already saved to the chosen destination is skipped, so re-viewing never saves twice — this holds regardless of the *Detect Duplicate Downloads* setting, which auto-save does not use.

Every surface has the same **Filter Mode**: `All` saves everything except what you exclude; `Selected` saves only what you pick. Each mode keeps its own list, so switching back and forth never destroys the other. Lists are per-account, per-surface, and independent of the Manually Mark Seen lists.

- **Stories**: Auto-saves story photos and videos as you watch them. Keyed by user.
  - **Excluded / Selected Users**: Manageable from the list itself (add by username) or from the story action menu (*Toggle Story Auto-Save*), which adds or removes the user whose story you're watching.
- **Messages**: Auto-saves view-once and replayable DM photos and videos as you open them — the media you otherwise can't get back. Keyed by **chat**, so group threads work without resolving a per-message sender.
  - **Excluded / Selected Chats**: Manageable from the list itself (add by username, which resolves your 1:1 thread with them) or from the visual message viewer's action menu (*Toggle Chat Auto-Save*). Groups can only be added from the viewer.
- **Instants**: Auto-saves instants as you open them. Keyed by **username**, since a resolved snap carries no author id — which also means the list can be curated by typing a username, with no lookup needed.
  - **Excluded / Selected Users**: Manageable from the list itself (add by username) or from the Instants action menu (*Toggle Instant Auto-Save*), which adds or removes the author of the instant on screen. Turning it on re-checks the instant you're looking at, so the current one is saved without tapping forward.
- **Save To**: `Sparkle Gallery` keeps auto-saved media inside the tweak; `Photos App` saves it to your system photo library (iOS asks for photo library permission the first time). The skip-if-already-saved check follows the destination you pick, so switching destinations re-saves items the new one doesn't have yet — and deleting an item from its destination lets it be saved again next time you view it.
- **Photo Quality** / **Video Quality**: Quality tier for auto-saved media. `Default` takes Instagram's ready-to-play file — fastest, no re-encode per item; `High` merges DASH video + audio for best quality at the cost of an FFmpeg pass per item (**requires FFmpegKit**). Auto-save never prompts, so there is no `Always Ask`.
- **Keep in Download History**: Auto-saves are pruned from the download history once saved. Enable to keep them listed.
- **Notifications**: Feedback is per viewing session, not per item — tapping through twenty stories costs two toasts, not forty. All of it follows the **Auto-Save** row under *Notifications › Events*:
  - *Story / DM / Instants Auto-Save Started*: posted once, on the session's first save.
  - *Auto-Save Summary*: posted at the end with the number of items saved; tap it to open the Gallery (or the Photos app, following the destination). It waits for every download and DASH merge to finish, so the count is final.
  - *Auto-Save Still Working*: only when you leave the viewer while items are mid-flight (typically `High` video quality muxing DASH audio), explaining why the summary hasn't arrived yet.

### Behavior
- **Detect Duplicate Downloads**: Skips media already saved: Gallery checks are exact by persistent media identity; Photos checks cover saves Sparkle recorded while tracking is enabled. Existing Photos-library items cannot be discovered retroactively.
- **Parallel Downloads**: Limits concurrent download work from 1–4 (default 2) across direct saves, carousel items, conversions, and DASH merge pipelines.
- **Continue in Background**: Keeps downloads running after you leave Instagram, covering the transfer, any conversion, and the final save. iOS normally allows only a short window for this, so when a download outlasts it Sparkle plays a silent track to stay awake. The track mixes with other audio, claims no Now Playing entry, and stops the moment the queue empties or you return to the app. On by default.
- **Notify When Finished**: Posts a system notification when the queue finishes while you are away, reporting how many items were saved and how many failed. Tapping it opens Download History. Only fires on a genuine finish in the background, never when you return to the app yourself, and only when *Continue in Background* is on. Notification permission is requested when you switch this on, never on its own; if Instagram is not allowed to send notifications, switching it on says so and offers to open iOS Settings. Off by default.

### Saving
- **Save to Custom Album**: Toggles saving Photos-destination downloads to a specific custom album in the iOS Photos app.
- **Album Name**: Configures the title of the custom Photos album (defaults to "Sparkle", disabled when the toggle is off). If empty, saving falls back to the default Recents camera roll.
- **File Names**: Names the files you save or share after their content instead of Sparkle's internal layout. A live preview at the top of the page shows the result as a file under the Sparkle icon.
  - **Use Custom Names For**: **Save to Photos** (downloads, trimmed clips, extracted frames and edited photos; the name shows in the photo's details and when exported or AirDropped) and **Share and Save to Files** (share sheets, audio Save to Files, edited photos, and sharing from the Gallery or Deleted Messages). Both off by default.
  - **Name Parts**: One list of Username, Source, Posted Date, Save Date and Post ID: check the parts to include and drag to order them (default Username + Posted Date). Without a username the source label stands in. Files that would get the same name, like a carousel's slides, are numbered.
  - **Separator** (underscore, hyphen, space) and **Date Style** (`2026-11-04_18.30.12`, compact `20261104183012`, or date only).
  - The Gallery keeps its own file names, which carry each item's dates and attribution; shared Gallery items get a renamed copy, so their posted date still comes from the original.
- **History Limit**: Caps saved download actions at a configurable history limit (default 100 entries).

### Storage
- Each download keeps a **staged copy on disk** so its history entry stays previewable on tap; this staged data (plus staged source/preview scratch) is what the **Storage Usage → Downloads** figure counts. Clearing a download from history — via **Clear Finished Downloads**, a swipe-delete, or the history-limit trim — frees its staged copy automatically. Media already saved to Photos or the Gallery is never affected. On launch, Sparkle also sweeps any **orphaned** staged leftovers no longer tied to a history entry (interrupted downloads, crash leftovers, or backlog from older builds), so the cache stays bounded by your history without any manual step.

### Quality
- **Fetch 4K Images**: Mimics a desktop web browser to retrieve 4K/high-resolution image candidates from the web version of the Instagram API (fetched on-demand when downloading, copying, or displaying the quality picker — including downloads and copies started from the full-screen media preview).
- **Default Photo Quality**: `Max` / `High` / `Medium` / `Low` (or `Always Ask`). `Max` leverages web 4K image candidates when enabled; disabling the 4K switch automatically adjusts the setting to `High` and disables `Max`.
- **Quality Picker Sheet ("Always Ask")**: Cleanly groups photo candidates into dedicated **Web API** and **Mobile API** sections, removes cropped grid thumbnails (e.g. 1:1 cropped square thumbnails on non-1:1 posts), deduplicates identical resolutions, and strips technical subtitle clutter (`11.8 Megapixels • 3:4`). In bulk downloads, presents a single **Batch Quality** action sheet (`Max`, `High`, `Medium`, `Low`) to choose quality once for all items in the batch.
- **Copied Download Links**: Copy Download URL follows the same photo and video quality settings as a download, including the picker sheet (single item) and the Batch Quality sheet (bulk) when set to `Always Ask`. Video links only offer ready-to-play files, since a DASH stream alone is silent or needs a merge.
- **Enhanced Media Resolution**: Requests higher-resolution media for downloads.
- **Default Video Quality**: Save/share quality. `High` merges DASH video + audio; `Default` uses ready-to-play files; `Always Ask` prompts each time. **Requires FFmpegKit** for the merge/quality options.
- **Ready-to-Play Fallback**: Instagram builds a ready-to-play file on request and sometimes can't (often on new reels), answering "busy" or a server error. Sparkle retries once, then downloads the closest-resolution DASH video and audio and merges them instead, in the same Downloads entry. Without FFmpegKit there is nothing to merge, so the download fails with a "try again" message.
- **Encoding Settings**: How videos are re-encoded, which only happens when merging a DASH download and when trimming or cropping (requires FFmpegKit). Each group's info sheet gives a one-line rule per setting plus a short note on every option. With **Advanced Encoding** off, a single **Encoding Speed** picks libx264's effort while the file stays near Instagram's size. With it on:
  - **Video Codec**: **Software (libx264)** (default, best quality per MB, honors every option) or **Hardware (VideoToolbox)** (much faster, needs about twice the bitrate for the same quality; its automatic bitrate is doubled to match). The libx264-only rows (**Preset**, **H.264 Profile**, **H.264 Level**, **CRF**) hide while VideoToolbox is selected.
  - **CRF** (1 to 51) takes priority over **Video Bitrate**; an empty bitrate follows the source, kept between 2.5 and 50 Mbps.
  - **Max Resolution** names the shorter side (`720p` turns a 1080 x 1920 reel into 720 x 1280) and never enlarges a smaller video.
  - **Audio Bitrate** / **Audio Channels** apply when audio is re-encoded (trims); merged downloads keep Instagram's audio untouched.
  - Output is always 8-bit 4:2:0 with the index moved to the front of the file, so 10-bit HDR sources encode instead of failing.
  - A **Reset Encoding Settings** button restores every advanced encoding option to its default (the toggle stays on).
- **View Encoding Logs**: Inspect and share the FFmpeg loader/merge logs.

### Audio
- **Audio Downloads**: Adds audio actions (save/share/copy download URL) to supported media.
- **Audio Page Button**: Adds an action button to the music/audio page. On the redesigned page it is a glass circle beside the bookmark and more buttons, shows the default action's icon, and hides with them when the header collapses.
- **Audio Page Default Action**: Default tap action for the audio page button: `Save Audio to Files`, `Share Audio`, `Save Audio to Gallery`, `Play Audio`, `Copy Audio Download URL`, or `None`.

---

## Profile Analyzer

Fetches your account's full followers and following lists through Instagram's
private API, stores a local snapshot, and surfaces relationship insights. Runs
in the background: start an analysis and keep using the app; a notification pill
reports progress and completion. Data is stored locally per account and never
uploaded. Accounts with more than 13,000 total connections (followers + following)
can't be analyzed because a single scan would hit Instagram's rate limits.

### Analyzer
- **Open Profile Analyzer**: Dashboard with your profile header (avatar, @username, and posts/followers/following — your identity shows even before the first scan), a Scan Now/Again button that intermittently surfaces when you last analyzed (while any scan runs, manual or Auto Refresh, it shows a stop icon; tap it to stop the scan without saving results), and the insight categories below.
- **Auto Refresh**: Scans again on its own when you open Instagram and your last scan is older than the interval you pick (**Every Day**, **Every 3 Days**, **Every Week**, **Every 2 Weeks**, or **Off**). Set per account under **Options**. It needs one manual scan first, waits until the launch has settled, pauses in Low Power Mode, and waits an hour before retrying a failed scan so it can't hammer Instagram's rate limits.
- **Insights** (always available after a scan):
  - **Mutual Followers**: accounts you follow that also follow you.
  - **Not Following You Back**: accounts you follow that don't follow you.
  - **You Don't Follow Back**: accounts that follow you that you don't follow.
- **Changes** (accumulate across scans: re-running never wipes the history):
  - **New Followers** / **Lost Followers**: everyone gained or lost since tracking began.
  - **You Started Following** / **You Unfollowed**: your following changes over time.
  - **Profile Updates**: username, name, or profile-picture changes for tracked accounts.
  - Each category badges the number of changes you haven't looked at yet; inside, unseen changes are grouped under **Latest** above previously-seen ones under **Previous**. Opening a category clears its badge.
  - **Swipe any change to delete it** once you've seen it: the entry is dropped from the stored history and the category's count drops to match. Only that entry goes; the rest of the history and your snapshots are untouched.
- Each list supports search, sorting (A–Z / Z–A / default), tapping a row to open the profile, and an inline follow button with live follow-state resolution. The button is Instagram's own control, so it matches the app exactly and shows **Follow**, **Following**, **Requested**, and **Follow back**. Because it is Instagram's, its label follows Instagram's language rather than Sparkle's.

### Tracking
- **Track Visited Profiles**: Records the profiles you open so you can review who you visit most (with first/last-seen and a visit count). Most-recent, most-visited, and alphabetical sorts; swipe to remove an entry, or clear the whole history from the list's **More** menu. Stored locally.

### Maintenance
- **Reset Profile Analyzer Data**: Deletes all stored snapshots, the change history, and visited-profile history.
- **Refresh Profile Pictures**: Avatars self-heal: when a stored CDN URL has expired, Sparkle silently re-resolves a fresh one from Instagram, so simply reopening a list restores missing pictures. A list's **More** menu force-refreshes them all, and individual placeholders can be tapped to retry. Profile pictures are a shared cache managed under **Data & Settings › Storage**.

### Notifications
- **Profile Analyzer**: A progress pill while an analysis runs and a pill + haptic when it finishes, set by the **Profile Analyzer** row under *Notifications › Events*. A failed analysis is always reported. An **Auto Refresh** shows a short notice when it starts and reports only if it found changes (for example *New Followers: 2*); tap either to open the analyzer.

---

## Notifications

The Sparkle notification pill is configurable.

### Style
- **Style**: **Instagram** (default on new installs) or **Sparkle Pill** (kept by installs from before v1.7.0). **Instagram** draws every Sparkle notification with Instagram's own toast view, the one it uses for confirmations like "Removed from Saved". The toast follows the app's light or dark appearance, uses Instagram's outline icons, shows download progress as a ring in place of the icon with a **Cancel** button and the progress line in fixed-width digits so the toast holds still while it counts, and appears everywhere the pill does, including over Settings, the Gallery and the full-screen preview. It also moves like Instagram's toast: it slides in from the screen edge on Instagram's own spring and slides back out the same way, with no fade or scale. At the bottom it rests where Instagram rests its own: just above the tab bar, a toolbar, the bottom search bar or the keyboard, and right on top of the Direct composer. Position, duration, tap, and swipe to dismiss work as with the pill.
- **Live preview**: The top of the page shows a sample notification in the chosen style. It changes in place as you adjust glow or tint or switch between light and dark, and is replaced only when the style or Liquid Glass changes. Tapping it steps through success, error and info, a download that runs from 0 to 100% and starts again, and the spinning pill shown while Sparkle looks something up. Changing **Download Progress** switches it to the download so the new line is visible.

### Appearance
Rows follow the chosen style.
- **Glow** (Sparkle Pill): Soft glow around the pill in the result's color: green for success, red for errors, blue otherwise.
- **Liquid Glass** (Sparkle Pill, iOS 26 and later only): Draws the pill with Liquid Glass instead of the standard blur.
- **Tint by Result** (Instagram): Tints the toast in the result's color. Same setting as Glow.
- **Pill Toasts** **(restart)** (Instagram, iOS 26 and later, Instagram 450 and later): Instagram's newer toast design, which rounds its toasts into pills. Instagram turns it on per account; **Default** follows that, **On** and **Off** override it. It applies to Instagram's own toasts as well as Sparkle's, and only while the Instagram style is chosen. Toasts with a **Cancel** button stay full width, as in Instagram. In the Instagram style, toasts with a subtitle stay pills too, where Instagram itself would round them into a rectangle. Hidden before iOS 26 because the design draws its background with Liquid Glass and has nothing to fall back on.

### Behavior
- **Position**: Top or bottom. Notifications enter and leave on that edge. At the bottom they rest just above whatever is there when they appear: the tab bar, a toolbar, the bottom search bar or the keyboard, and right on top of the Direct composer. On a screen with none of those they sit lower, just above the bottom edge.
- **Duration**: Auto-dismiss delay (0.5–5.0s).
- **Download Progress**: What the line under a running download shows: percent, size, both, or off. Off hides only those figures: other notifications keep their subtitles, and when several downloads run the queue position (2 of 3) still shows.

### Confirmations / Events
Notifications are grouped by what they tell you rather than by the screen that sent them. Each group has one setting: **Banner and Haptic** (default), **Banner Only**, **Haptic Only**, or **Off**.

- **Confirmations** echo something you just did: **Downloads & Saves** (saving, sharing, reposting, playing audio, and the progress pill of a running download), **Copies**, **Mark as Seen**, **Lists & Pins** (seen, auto-save and activity lists, hidden chats, search and share sheet pins), **Data & Backups** (Gallery deletes and imports, settings export and import, clearing the cache, Download History, Deleted Messages, cached profile pictures or Seen Locally, and clearing or resetting Profile Analyzer), and **Other Actions** (fake location changes and saved places, passcode changes, encoding logs).
- **Events** report something that happened without you: **Activity**, **Unsent Messages**, **Removed Reactions**, **Auto-Save**, **Profile Analyzer**, and **Language Packs**. Which activity events notify you at all is still chosen under *Messages › Activity Notifications*.
- Opening something (a profile, the original post, story mentions, a thumbnail, settings, the share sheet) no longer shows a banner, since what opened is the confirmation; the tap still plays its haptic. A loading pill still shows while Sparkle looks something up before opening it.

### Errors
- Errors always show a banner, whatever a group is set to, so a failed action never looks like it did nothing. That includes downloads whose group is set to Haptic Only or Off: they run without a progress pill but still report a failure, and a batch share or copy still completes.
- **Haptic on Errors**: Whether errors also vibrate. On by default.

Settings from before this change carry over: a group stays on unless every notification in it was switched off, and a group whose banners were all off but whose haptics were not becomes Haptic Only.

---

## Tools

### FLEX
- **Open FLEX Now**, **Three-finger Hold**, **Open on App Launch**, **Open on App Focus**. Requires `libFLEX.dylib` to be bundled (build the ipa with `--flex` flag or install `libFLEX.dylib` if jailbroken).

### Tweak
- **Shortcut Haptics**: Haptic feedback when a tab hold or the profile menu shortcut opens something. A clipboard hold taps only once something opens.
- **Show Settings on App Launch**.
- **Disable All Settings**: Master kill switch; only Settings access remains. **(restart)**
- **Show Onboarding**: Replays the first-run introduction sheet at any time.
- **Show What's New**: Replays this release's What's New sheet at any time.
- **Show NEW Labels**: Settings added in this version carry a NEW label, and the pages that contain one show a dot. Choose Until Seen (the label clears after you have seen the row), Until Next Update (it stays for the whole release), or Off.
- **Reset Safe Startup Mode**: Clears Sparkle's failed-launch counters and re-enables feature hooks after the launch failsafe kicked in.

### Diagnostics
- **Debug Button**: A floating button that stays above every Instagram screen, including stories and sheets. Drag it to either side of the screen. Its menu:
  - **Inspect Element**: Tap anything on screen to report the element under your finger (skipping the empty layout containers stacked above it), what receives the touch there, and every view drawn over it.
  - **Reports**: Built to attach to a bug report, shared as a `.txt` file or copied as text.
    - **Screen Report**: Sparkle, Instagram, SDK and iOS versions, the install path, the view controller tree, and the settings changed from their defaults.
    - **View Hierarchy**: Every visible view on screen.
    - **Include Text**: Reports leave out on-screen text (usernames, captions, messages) unless this is on. It turns itself off again at the next launch.
  - **Network**: Records only the moment you care about: **Clear and Record**, reproduce it, then **Stop and Show Requests**. Also **Resume Recording**, **Show Requests** and **Clear**.
  - **Open FLEX** (when bundled) and **Hide Button**.
- **Network Interceptor**: Records Instagram's own requests and responses, including GraphQL queries (by name, with decoded variables) and media, which FLEX's network log cannot see. Filter by All, API, GraphQL, Media or Errors and search by URL, query or surface. Each request shows its headers, body and response, and can be copied as cURL or exported as JSON. Nothing is hooked until recording is first turned on. Recordings stay in memory until Instagram closes. Your session token, cookies, device identifiers and IP address are removed as requests are recorded, so copies, exports and screenshots are safe to share; responses still contain what Instagram showed you, such as usernames and captions. Because the session is removed, a copied cURL command has to be given your own credentials before it can be replayed. Realtime traffic (Direct messages, typing, presence) is not included.
- **Notification Support**: Checks whether this install can receive Instagram's push notifications and gives a verdict of Full, Partial or No notifications with the fix to try. It reads the install type and certificate expiry, the bundle ID, the push entitlement, notification permission and previews, push registration, sender photos, and, for the notification extension, whether it is installed, its app groups, its shared login and whether the sideload fix is loaded into it. The extension's details come from its signature on disk, so nothing has to run inside it. **Copy Report** leaves out the certificate owner so it can go into a bug report. Nothing is changed.

### Settings Lock
- **Enable Settings Passcode Lock** + **Change Settings Passcode**: Uses an independent keychain-backed passcode and Face ID / Touch ID unlock. Protects full Settings and topic sheets opened from action buttons; Settings remains unlocked until its modal is dismissed.

### Instagram
- **Hide TestFlight Popup**: Suppresses the Instagram Beta update popup. This is always active on release builds to support sideloading (and is configurable on developer builds).
- **Fix Duplicate Notifications**: Drops the local copy Instagram re-adds for a push its notification extension is already delivering. Instagram normally handles this itself, so leave it off unless duplicates actually reach you.

---

## Data & Settings

### Storage
- **Storage Usage**: Total on-device space used by all Sparkle data, with a per-feature breakdown (Gallery, Downloads, Deleted Messages, Profile Analyzer, the shared Profile Pictures cache, and imported Fonts). Includes **Clear Cached Profile Pictures**, which frees the app-wide avatar cache (pictures re-download as needed). Instagram's own cache is not included.

### Backup & Transfer
- **Export / Import**: Export/import any combination of **Settings**, **Gallery** media + metadata, **Deleted Messages**, and **Profile Analyzer** data to a single `.zip` file. Media Recovery Cache assets are intentionally excluded until they belong to an unsent message. Imports also accept backups re-compressed by Files, iCloud, or desktop tools.

### Reset
- **Reset All Settings**: Restore every preference to its default value. When **per-account settings** is on, a prompt first asks whether to reset **All Accounts** or **This Account Only** (like Export) — a per-account reset clears only the active account's overrides and leaves other accounts untouched.
- Individual **configurable** settings can also be reset in place, without wiping everything: **Reset Encoding Settings** on the Advanced Encoding page, and **Reset to Default** at the bottom of each surface's **Configure Actions** editor (resets that surface's menu sections, default action, and bulk menus only).

## About

### Updates
- **Update prompt**: A little after launch, when a newer Sparkle is out, a compact sheet shows the new version against yours. Dragging the sheet up (the hint under the version says so; tapping it works too) grows it to full height with the changelog, which is already loaded by then and lists only the versions you do not have yet (**Show Earlier Versions** brings back the rest), with **Update**, **Not Now** and **Skip** still at the bottom; swiping down returns to the compact sheet. If the changelog cannot load, **Retry** or **Open in Safari**. It comes back on every launch until you update or tap **Skip vX.Y.Z**, which silences that version only; **Not Now** waits for the next launch; the sheet cannot be swiped or tapped away, so it is never dismissed unread. The main button opens the package in Sileo, Zebra or Cydia on jailbroken devices. On sideloaded installs it downloads the update (below), or opens the Telegram channel for a release published without a downloadable IPA. It waits for whatever else is on screen to close rather than covering it.
- **Update install (sideloaded installs)**: **Update** grows the sheet into a list of the apps that install your apps, each shown with its own icon, the same way dragging it up opens the changelog, and hands the update to the one you pick. Next time the button reads **Update with** that app and goes straight to it; **Use a Different App** opens the list again. **Back**, or dragging the sheet down, returns to the version, **Cancel** closes the sheet, and dragging it up again opens the changelog. Inside LiveContainer, LiveContainer comes first: it cannot take the link from a running app, so Sparkle copies the download link and opens LiveContainer, where you paste it into **Install from URL** and replace the installed copy. Then a build without app extensions lists AltStore and SideStore, then Feather or RyukSign, KSign and FlareStore; a full build lists Feather or RyukSign first, then KSign and FlareStore. Feather and RyukSign share a row that shows whichever one you have (RyukSign when both are installed, since it answers Feather's link). Those apps get the release's download link from the signed release list for your build (a build that needs a newer iOS is never offered), then download, sign and install it themselves. If the app is not installed, Sparkle says so and you can pick another. The new copy replaces this one when signed with the same bundle ID and certificate type as before, otherwise it installs beside it or is refused.
- **Update download (Other App)**: **Other App** downloads the IPA here instead and shows its progress in the notification pill. It keeps downloading while Instagram is in the background (with **Continue in Background** on, Instagram also stays running until it is done, as for media downloads), picks up where it stopped after a dropped connection or a pause (the pill's close button), and needs room for the IPA twice over, since the installing app makes its own copy. The file must match the release's size and SHA-256 exactly, or it is deleted. When it is ready, tap the pill to hand it from the share sheet to the app that installs your apps. With notifications for Downloads & Saves turned off, the share sheet opens by itself when the download is ready. Under LiveContainer, save it to Files and import it in LiveContainer. If it finishes or fails while Instagram is in the background, a system notification says so (when Instagram is allowed to send notifications): tap it to install the update, or to try again. The download is deleted once you are on the new version. Its pills follow **Downloads & Saves**.
- **Sparkle version row**: Shows what the last check found: **Up to Date**, or an **Update** badge. Tapping it opens the update sheet, even for a skipped version, or checks again right away.
- **Changelog**: Every release's notes inside the app, with the version you have labeled **Installed**. Needs a connection; if it cannot load, **Retry** or **Open in Safari**.

### Feedback
- **Report a Bug**: Opens Sparkle's GitHub bug form with the environment section already filled in: Sparkle and Instagram versions, device model and iOS version. The **Sparkle Safe Mode** alert offers the same form.
- **Request a Feature**: Opens the GitHub feature request form.
