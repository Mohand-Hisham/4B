# 4B: Mobile Design

Source: [Figma file](https://www.figma.com/design/KMjIPjwJCHV7Mu9ZWD2ac1/4B-Ride-hailing-Design-System?node-id=10-2), exported on 2026-12-26 to [docs/design](design). The driver frames, D01 to D45, are in [driver.pdf](design/driver.pdf). This document records its values, says which phase builds each screen, and lists what is missing.

Figma decides the look. [PRD.md](PRD.md) decides behaviour. If the Figma file changes, export the frames again and update this document in the same pull request.

## 1. Colour

Hibiscus is the brand colour. No map feature uses it, so the route always stands out. Screens use roles, never palette values.

### Palette

| | 0 | 50 | 100 | 200 | 300 | 400 | 500 | 600 | 700 | 800 | 900 | 950 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Hibiscus | | `#FDF2F7` | `#FBE3EE` | `#F5C2DA` | `#EE97BF` | `#E0649B` | `#C7357A` | `#A3195B` | `#84124A` | `#640F39` | `#430A26` | |
| Ink | `#FFFFFF` | `#F7F6F8` | `#EFEDF1` | `#E0DDE4` | `#C9C4CF` | `#9D96A6` | `#696273` | `#565060` | `#3D3846` | `#29252F` | `#1C1921` | `#121015` |
| Saffron | | | `#FDF0D2` | | `#F8D078` | | `#EBA91F` | | `#8A5A00` | | `#3D2800` | |
| Green | | | `#DDF3E6` | | `#7DD3A2` | | | `#14794A` | | | `#0C3321` | |
| Vermilion | | | `#FDE5DC` | | `#FF9F80` | | | `#C03A0B` | | | `#471705` | |
| Blue | | | `#DFEBFB` | | `#8DBBF2` | | | `#1F62B5` | | | `#0E2A4D` | |

### Roles

| Role | Light | Dark |
|---|---|---|
| `surface/page` | ink/50 | ink/950 |
| `surface/card` | ink/0 | ink/900 |
| `surface/sheet` | ink/0 | ink/800 |
| `surface/field` | ink/100 | ink/700 |
| `surface/selected` | hibiscus/50 | hibiscus/900 |
| `surface/disabled` | ink/100 | ink/700 |
| `surface/scrim` | ink/900 at 48% (measured) | black at 64% (measured) |
| `brand/default` | hibiscus/600 | hibiscus/500 |
| `brand/pressed` | hibiscus/700 | hibiscus/600 |
| `brand/subtle` | hibiscus/100 | hibiscus/800 |
| `brand/on` | ink/0 | ink/0 |
| `text/primary` | ink/900 | ink/50 |
| `text/secondary` | ink/600 | ink/300 |
| `text/placeholder` | ink/500 | ink/300 |
| `text/disabled` | ink/400 | ink/500 |
| `text/brand` | hibiscus/600 | hibiscus/300 |
| `border/subtle` | ink/200 | ink/700 |
| `border/strong` | ink/500 | ink/400 |
| `border/focus` | hibiscus/600 | hibiscus/300 |
| `status/success` | green/600 | green/300 |
| `status/success-subtle` | green/100 | green/900 |
| `status/warning` | saffron/700 | saffron/300 |
| `status/warning-subtle` | saffron/100 | saffron/900 |
| `status/danger` | vermilion/600 | vermilion/300 |
| `status/danger-subtle` | vermilion/100 | vermilion/900 |
| `status/info` | blue/600 | blue/300 |
| `status/info-subtle` | blue/100 | blue/900 |
| `status/on` | ink/0 | ink/950 |
| `status/rating` | saffron/500 | saffron/300 |
| `map/land` | ink/100 | ink/950 |
| `map/road` | ink/0 | ink/700 |
| `map/road-edge` | ink/400 | ink/400 |
| `map/water` | blue/100 | blue/900 |
| `map/park` | green/100 | green/900 |
| `map/route` | hibiscus/600 | hibiscus/300 |
| `map/pickup` | ink/900 | ink/0 |

**Contrast:** the text pairs checked, including button labels, status text and placeholders, are at least 4.5:1 in both themes. Light rating stars on white are only 2:1, so always show the score as a number or a label too.

## 2. Type

Readex Pro in every style, for Latin and Arabic. The font is bundled with the apps, not downloaded when they run.

| Style | Size/line height | Weight | Use |
|---|---|---|---|
| Display | 32/40 | SemiBold | Login and empty states |
| Fare | 28/32 | SemiBold | Prices only |
| Title/Large | 24/32 | SemiBold | Screen and sheet titles |
| Title/Medium | 20/28 | SemiBold | Trip status |
| Title/Small | 17/24 | SemiBold | Ride and driver names |
| Body/Large | 16/24 | Regular | Inputs and main copy |
| Body/Medium | 14/20 | Regular | Supporting copy |
| Label/Large | 16/24 | Medium | Buttons |
| Label/Medium | 14/20 | Medium | Chips and field labels |
| Caption | 12/16 | Regular | Notes and map labels |

## 3. Space, shape and elevation

- **Spacing:** 4, 8, 12, 16, 20, 24, 32, 40, 56. Screen edges use 20; sheets and cards use 16 to 24.
- **Radius:** `sm` 8 for chips, `md` 12 for inputs, `lg` 16 for cards, `xl` 28 for bottom sheets, `full` for buttons, avatars and pins.
- **Elevation:** only for things that float over the map. There are two levels in each theme. The export gives no numbers, so these are matched by eye, as you asked:

| Level | Offset | Blur in Figma | Light | Dark |
|---|---|---|---|---|
| Card | 2 down | 8 | ink/900 at 8% | black at 30% |
| Sheet | 4 up | 24 | ink/900 at 12% | black at 50% |

Flutter spreads a shadow slightly further, so the sheet uses a blur of 20 there. The card shadow keeps its blur of 8, and is on the round buttons over the map.

## 4. Components

Sizes are measured from the exports, on a 390-wide frame.

| Component | Notes |
|---|---|
| Button | 52 high, full radius. Filled, outlined, text and danger. Danger uses `status/danger` with `status/on` |
| Icon button | 48 circle. Outlined on pages, raised on the map |
| Text field | 52 high, label above, helper or error below. A focused field has a border |
| Phone field | Fixed `+20`, then the number. Always reads left to right |
| Code field | Six boxes of about 48 by 56 with 12 between them. An error outlines all six |
| App bar | Back button at the start, centred title in Title/Small |
| Bottom sheet | `xl` top corners, handle 40 by 4 |
| Bottom navigation | Home, Trips, Account |
| Others | List row, card, checkbox, radio, switch, notice (info, success, warning), status chip, avatar with initials, plate, route summary, fare summary, vehicle option, message bubble, timeline, rating stars |

Two layout rules the frames don't show:

- At 200% text and on narrow phones, fixed heights become minimum heights and the code boxes shrink or wrap.
- Layouts mirror in Arabic; the map, phone number and digits don't. Digits are Western in both languages.

Icons are from Lucide, which matches the frames. Icons that point along the reading direction flip in Arabic.

The Arabic frames use friendly Egyptian Arabic. Take app wording from them where they exist.

## 5. Screens

### Rider

| Export | Screens, in order | Phase |
|---|---|---|
| [01-sign-in](design/01-sign-in.png) | Welcome and language, phone, code, code error, registration, terms, privacy, suspended | 1.5 |
| [02-places](design/02-places.png) | Location permission, home, search, confirm destination, saved places, outside the area | 3 |
| [03-prices](design/03-prices.png) | Choose a ride | 3 |
| | Promo code | 6 |
| | Price changed | 5 |
| [04-trip](design/04-trip.png) | Finding a driver, no drivers, on the way, driver here, on trip, change destination, cancel | 5 |
| | Chat, share, SOS | 7 |
| [05-after-trip](design/05-after-trip.png) | Arrived and fare | 5; promo line in 6 |
| | Rate the trip | 7 |
| [06-trips-account](design/06-trips-account.png) | Trips, no trips, trip details | 5; "Report a problem" in 8 |
| | Account, settings | 1.5 for language, dark mode, documents and sign out. Each other row appears with its feature |
| | Trusted contacts | 7 |
| | Delete account | 9 |
| [07-connection](design/07-connection.png) | Account couldn't load | 1.5 |
| | Trip without a connection | 5 |
| [08-dark](design/08-dark.png) | Eight of these screens in dark | With each screen |
| [09-arabic](design/09-arabic.png) | Seven of these screens in Arabic | With each screen |

### Driver

| Frames | Screens | Phase |
|---|---|---|
| D01 to D04, D45 | Welcome, sign-in, registration, suspended | 1.5 |
| D41, D43 | Account and settings | 1.5 for the same rows as the rider app. Each other row appears with its feature |
| D05 to D12, D42 | Setup progress, details, vehicle, documents, rejected, in review, approved, document list | 2 |
| D46 to D48, and new versions of D07 and D08, in [driver-additions](design/driver-additions.png) | Add the criminal record, edit the vehicle, application rejected, vehicle with its year, documents with the criminal record | 2 |
| D13 to D15, D17 | Offline, online, location off, document expired | 5 |
| D19 to D28, D31 | Offer, trip taken, pickup, waiting, no-show, on trip, destination changed, reasons, cancel | 5 |
| D44 | Trip without a connection | 5 |
| D16, D18 | Debt limit reached, cash not confirmed | 6 |
| D32 to D34 | Collect cash, rider didn't pay, trip complete | 6 |
| D36 to D40 | Earnings, day, trip, balance, no earnings | 6; "Report a problem" in 8 |
| D29, D30, D35 | Chat, SOS, rate the rider | 7 |

Screens without a dark or Arabic frame use the same layout with the dark roles or mirrored.

A row, button or sentence for something that isn't built yet is left out, not shown disabled. For example, the privacy page can't say that accounts can be deleted from Settings before Phase 9.

### Differences from the frames in Phase 1.5

- The countdown to a new code uses `text/secondary`, not the disabled colour, which is too faint to read.
- Registration's back button signs out, and is announced that way, because the person is already signed in.
- The language list in Settings has no frame. It is a bottom sheet with the radio rows from "Cancel this trip?".
- The welcome screen puts the language already on screen first.
- "Contact support" opens a bottom sheet with an email address. Tapping it copies it. The frames don't show what the button opens. The address is a placeholder, and public builds hide the button until there is a real one.

### Frames added for Phase 2

[driver-additions](design/driver-additions.png) was drawn from the app's components on 2026-12-26, at your request, and isn't in Figma. Its D07 and D08 replace the ones in the driver PDF, and D42 gets the same criminal record row. You settled these points the same day:

- D46 asks for the issue date instead of an expiry date, and says how old the certificate may be.
- D47: a driver can't go online until staff approve the vehicle change in the admin site.
- D48 shows the reviewer's reason. The driver can't apply again in the app, but staff can change the decision in the admin site.

### Differences from the frames in Phase 2

- **D05:** a finished step can be tapped to correct it, and a returned application shows the reviewer's note. The first step says 2 min, because the frames only show it as done.
- **D08:** a document that is saved but not sent shows "Added". The frame shows review results there, but nobody reviews an application before it is sent.
- **D10:** has two photo boxes, front and back, like D09.
- **D11:** keeps the navigation bar, so the driver can reach Account. It doesn't promise a message when the review is finished, because push arrives in Phase 7.
- **D12:** says that trips haven't started and offers "Continue", because going online arrives in Phase 5. It appears once for each approval.
- **D41:** the Vehicle and Documents rows appear once the application is sent.
- **D42:** lists the documents in the same order as D08.
- **D47:** "Send for review" is off until something changes, and a line under the plate says that a new plate needs a new licence.

**Screens without a frame**, built from the same components: the list of areas and the choice between camera and photos (bottom sheets), the calendar (Flutter's own, in 4B colours), and an expired document in D42. These home screens use the layout of D11: "We're checking your vehicle", "We couldn't approve your vehicle", "A document needs your attention", and "We're checking your documents" for an approved driver whose expired document has a replacement waiting.

### Differences from the frames in Phase 3

- **All maps:** these are real maps, so they show more streets and names than the frames. They are light in both themes and keep the colours of OpenFreeMap's Liberty style, with buildings and landmarks. You decided this on 2026-12-28, because roads in the map roles have a contrast of only 1.67:1 in dark and 1.16:1 in light. The pins and the route use the light roles there. `map/road-edge` isn't in Figma: it outlines small streets. The other map roles still colour the drawn map on the welcome screen and the background without a connection. A line at the lower edge names the sources of the map, which their licences require. It opens a list with links. However long the sheet is, room for the back button and the credits stays free above it, and the sheet scrolls.
- **Location permission:** appears until the rider answers once, and has no navigation bar.
- **Home:** the navigation bar has no Trips tab until Phase 5. The sheet shows up to three saved places, and none until some are saved.
- **Plan your ride:** saved places show as quick choices before anything is typed. The pickup has a "Use my location" row. "See prices" appears once both places are set. Every result has the pin icon, because recent places aren't kept yet.
- **Confirm destination and outside the area:** the pin stays in the middle and the map moves under it, so the same screen also picks a place on the map. In the frames the pin is off-centre.
- **Choose a ride:** shows only the seats, as you decided; the minutes to pickup arrive in Phase 5. The promo code row arrives in Phase 6 and the request button in Phase 5. A notice says that these are test prices.

**Screens without a frame**, built from the same components, as you decided on 2026-12-27:

- Bottom sheets: location turned off, location blocked, position not found, delete a saved place, and the sources of the map.
- The confirm screen for a pickup and for a saved place, also outside the area.
- Prices loading, not available, and run out after 5 minutes.
- Add, edit and find a saved place, and the empty list.
- Search results loading, empty and failed.

## 6. Added by the design

These were not in the PRD before the design. They are now requirements.

| Addition | Requirement | Phase |
|---|---|---|
| Welcome screen with a language choice | ACC-3 | 1.5 |
| Dark mode setting. Follows the device until changed | ACC-6 | 1.5 |
| Saved places | RID-13 | 3 |
| Setting for trip update notifications | ACC-7 | 7 |
| "Report a problem" on a past trip | RID-14, DRV-11 | 8 |
| Setting for the trip offer sound | DRV-12 | 5 |
| Driver's full name, date of birth and area | DRV-1 | 2 |
| Front and back photo of a document | DRV-2 | 2 |

## 7. Open questions

| # | Question | Needed by |
|---|---|---|
| 1 | The driver setup has no criminal record document, but SECURITY.md lists one. Is it needed? **Answered 2026-12-26: yes.** Drivers upload one. Its frame is D46 | Phase 2 |
| 2 | "Contact support" needs a real address or number. For now it uses the placeholder `support@example.com`, as you asked, and public builds hide it | Phase 11 |
| 3 | Ride options show minutes to pickup, and trips show minutes left. Nothing in the backend calculates either. A rough figure from distance is free; an accurate one needs a call to the map service for each driver. **Answered 2026-12-27 for ride options:** they show only the seats, and Phase 5 adds the minutes to pickup | Phase 5 |
| 4 | "Share with Mona" and "Tell my trusted contacts" imply that 4B sends the message. That needs a paid provider. The alternative opens the phone's own messaging app | Phase 7 |
| 5 | D07 has no field for the vehicle's year, which the database plans to store and Comfort's "newer model" needs. Add the field? **Answered 2026-12-26: yes.** The vehicle form gets a year field | Phase 2 |
| 6 | D38 shows a driver the exact addresses of a finished trip. The privacy rules hide them after the trip, so it will show area names, like D37, unless you decide otherwise | Phase 6 |
| 7 | D33 offers "The rider paid part of it". Payments have no partial state yet. How should 4B record it? | Phase 6 |
| 8 | Help and Promo codes in Account have no screen behind them | Phase 6 |
| 9 | Does the criminal record certificate show an expiry date, or only an issue date? If only an issue date, how long does 4B accept it? **Answered 2026-12-26:** an issue date, accepted for 3 months | Phase 2 |
| 10 | D19 shows a driver the pickup address and the route before accepting. DRV-4 lists only the pickup distance, destination area, fare and earnings, so the server sends only those. Keep it that way? **Answered 2026-12-28: yes.** D19 is built without the pickup address, the pickup point and the route | Phase 5 |
| 11 | The trip screens show addresses, and D19 a district such as Downtown. A trip stores only points, and the only area so far is all of Cairo. Should 4B store the addresses with the trip, and add districts? **Answered 2026-12-28: yes, both.** The driver sees the addresses after accepting | Phase 5 |

**States without a frame**, designed or approved before their phase:

- Phase 1.5: loading, invalid phone number, missing name or consent, too many requests. Built from the same components.
- Phase 2: see [the differences above](#differences-from-the-frames-in-phase-2).
- Phase 3: see [the differences above](#differences-from-the-frames-in-phase-3).
- Phase 5: rider cancelled (driver app), driver cancelled and searching again, driver "last seen", waiting fee running, rider temporarily blocked.
- Phase 6: rejected promo code, waiting fee on the receipt.
- Phase 7: add or edit a contact, notification permission.
- Any phase: edit profile.
