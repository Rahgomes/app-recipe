# Explorer tester personas

Each persona is a way of using the app that scripted tests do not cover. The settings for each
engine (web viewport, Android font scale, iOS text size and device, theme, contrast, motion,
language) live in `personas.json`, the one file every engine reads. Names and profiles are fictional.

Languages: `base` is `EXPLORER_LOCALE` (the app's main language, default `en-US`); `other` is
`EXPLORER_OTHER_LOCALE` (default `es-ES`, or `en-US` when the main language is not English).

| id | Who they are | Looks for |
| --- | --- | --- |
| `senior-reader` | Age 62, reads everything, unfamiliar with jargon | Technical text, button that does not explain its action, step that assumes knowledge |
| `in-a-hurry` | Age 24, skips text, taps quickly, goes back midway | Double tap, going back while saving, lost state, dark theme |
| `low-vision` | Largest text and high contrast | Cut-off text, button pushed offscreen, contrast, small target |
| `budget-phone` | Cheap or small phone, poor network | Loading without feedback, screen that does not fit, button under the keyboard |
| `tablet` | Opens the app on a tablet or iPad | Stretched layout, wasted space, orientation |
| `offline` | Loses the network midway (web or Android) | Saving offline, error message, resuming when back online, duplicate data |
| `other-language` | Phone in another language, dark theme | Untranslated text, date, number and currency formats, longer text breaking the layout |
| `skeptic` | Reads terms, denies permissions, wants to leave | Denied permission, privacy, delete account, cancel subscription |
| `right-to-left` | Reads Arabic | Text, icons, arrows and swipes not mirrored |
| `interrupted` | Short bursts, leaves and comes back | Form lost after background or relaunch, step that restarts, duplicate submit |
| `newcomer` | New to apps, reads literally | Icon without a label, unexplained gesture, no way back, destructive action without confirmation |
| `heavy-data` | Power user: long names, emojis, many items | Truncation, slow lists, search, filters, sorting, totals |
| `breaker` | Types the wrong thing on purpose | Empty and invalid fields, very long or pasted text, double submit, unclear error |
| `calm` | Turns animations off | Animation still running, content that only shows after an animation |
| `color-blind` | Does not tell red from green (web screenshots simulate it) | Status, error or chart told apart only by color |
| `returning` | Comes back days later, new install or after logout | Data kept, login again, forgot password, restore purchase |
| `screen-reader` | Uses the app by element names only | Unnamed controls, names like "button", reading order, state not announced |
| `buyer` | Pays, cancels and restores (test purchases only) | Paywall clarity, price and period, plan shown after buying, cancel and restore |
| `notifier` | Lives on reminders and notifications | Permission timing, reminder time and time zone, notification or link opening the right screen |
| `two-accounts` | Shares the phone, switches accounts | Data, plan or notifications of the first account showing for the second |

## Choosing

Run 3 to 5 per round, picked for what the batch changed:

| The batch touched | Start with |
| --- | --- |
| A new screen or layout | `low-vision`, `budget-phone`, `tablet`, `right-to-left` |
| A form or data entry | `breaker`, `interrupted`, `in-a-hurry`, `screen-reader` |
| Text, onboarding or help | `newcomer`, `senior-reader`, `other-language` |
| Sync, offline or accounts | `offline`, `returning`, `two-accounts` |
| Payments | `buyer`, `skeptic` |
| Reminders and links | `notifier`, `interrupted` |
| Before a store submission | one round on each platform with `low-vision`, `budget-phone`, `tablet`, `newcomer`, `buyer` |

Default mission (no brief): complete onboarding to the main screen and accomplish the app's main
goal as this person would. With a brief: the brief's mission, in the persona's style.

Data the persona types: always fictional. Email `test+<persona>@example.com` (reserved domain,
never delivers), invented name and phone number, store test card. A test account created for
this purpose, never yours.
