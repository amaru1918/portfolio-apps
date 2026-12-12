# Subscriptions — App Store metadata

Bundle ID: `com.amaru1918.Subscriptions` · Version 1.0 · iPhone only · iOS 17+

## Name (max 30) — choose one

| # | English | Czech |
|---|---------|-------|
| 1 | Renewly: Subscription Tracker | Renewly: Přehled předplatných |
| 2 | Billtab – Subscriptions | Billtab – Předplatné |
| 3 | Duely: Bills & Free Trials | Duely: Platby a zkušební doby |

Name on the Home Screen (from InfoPlist.xcstrings): Subscriptions / Předplatné / Підписки / Подписки.

## Subtitle (max 30)

- EN: Monthly cost and due dates
- CS: Měsíční náklady a data plateb

## Keywords (max 100, comma-separated, no spaces after commas)

- EN: `subscription,tracker,bills,recurring,payments,trial,reminder,renewal,budget,monthly,yearly,cost`
- CS: `předplatné,platby,připomínka,zkušební doba,obnovení,rozpočet,měsíčně,ročně,výdaje,služby`

## Promotional text (max 170)

- EN: See what all your subscriptions cost per month and per year, and get a reminder before the next payment or before a free trial ends. No account, no bank access.
- CS: Podívejte se, kolik vás všechna předplatná stojí měsíčně a ročně, a nechte si připomenout další platbu i konec zkušební doby. Bez účtu a bez přístupu k bance.

## Description — English

Know what your subscriptions really cost — before the money leaves your account.

• Add any subscription: name, price, currency, how often you pay (week, month or year), the next payment date and a colour.
• Totals per month and per year. Weekly and yearly prices are converted, so everything adds up in one place.
• One list sorted by the next payment: what is due in the next 7 days, in the next 30 days and later.
• Free trials: mark a trial with its end date and see it right in the list.
• Reminders 1, 2 or 3 days before a payment or before a trial ends. The app asks for notification permission only when you turn a reminder on.
• Cost breakdown: see what each subscription adds to your monthly total.
• Several currencies? Each one gets its own total — nothing is converted with an outdated rate.
• Dark Mode, Dynamic Type and VoiceOver support.

Private by design: everything stays on your iPhone. No account, no bank connection, no ads, no tracking.

## Description — Czech

Zjistěte, kolik vás předplatná opravdu stojí — dřív, než peníze odejdou z účtu.

• Přidejte jakékoli předplatné: název, cenu, měnu, jak často platíte (týden, měsíc nebo rok), datum další platby a barvu.
• Součty za měsíc a za rok. Týdenní a roční ceny se přepočítají, takže vše sečtete na jednom místě.
• Jeden seznam seřazený podle další platby: co platíte v příštích 7 dnech, v příštích 30 dnech a později.
• Zkušební doby: označte zkušební dobu a datum jejího konce a uvidíte ji přímo v seznamu.
• Připomínky 1, 2 nebo 3 dny před platbou nebo před koncem zkušební doby. Aplikace žádá o povolení oznámení, až když připomínku zapnete.
• Rozpis nákladů: uvidíte, kolik ke měsíčnímu součtu přidává každé předplatné.
• Více měn? Každá má vlastní součet — nic se nepřepočítává zastaralým kurzem.
• Podpora tmavého režimu, dynamického písma a VoiceOveru.

Soukromí na prvním místě: vše zůstává ve vašem iPhonu. Žádný účet, žádné napojení na banku, žádné reklamy, žádné sledování.

## Category

- Primary: Finance
- Secondary: Productivity

## App Privacy

- Data Not Collected.
- Privacy Policy URL: https://amaru1918.github.io/portfolio-apps/subscriptions/privacy.html
- Support URL: https://amaru1918.github.io/portfolio-apps/subscriptions/support.html
- Contact email: amaru1918@gmail.com
- Hosted copies live in `docs/subscriptions/` (GitHub Pages, branch `main`, folder `/docs`). Edit `apps/Subscriptions/*.html`, then copy them there.

## Notes for App Review

The app works fully offline and needs no account. Reminders are local notifications; the permission prompt appears when you turn on "Remind me" while adding or editing a subscription. No real service names or logos are used: demo data shows generic names such as "Cloud Storage 2 TB".

## Age rating questionnaire → 4+

| Question | Answer |
|----------|--------|
| Parental Controls | No |
| Age Assurance | No |
| Unrestricted Web Access | No |
| User-Generated Content | No |
| Social Media | No |
| Messaging and Chat | No |
| Shared Location | No |
| Advertising | No |
| Profanity or Crude Humor | None |
| Horror/Fear Themes | None |
| Alcohol, Tobacco, or Drug Use or References | None |
| Dating and Relationships | No |
| Medical or Treatment Information | None |
| Health or Wellness Topics | No |
| Mature or Suggestive Themes | None |
| Sexual Content or Nudity | None |
| Graphic Sexual Content and Nudity | None |
| Cartoon or Fantasy Violence | None |
| Realistic Violence | None |
| Prolonged Graphic or Sadistic Realistic Violence | None |
| Guns or Other Weapons | None |
| Simulated Gambling | None |
| Contests | None |
| Gambling | No |
| Loot Boxes | No |

## Screenshots

5 × 6.9" (iPhone 17 Pro Max) from GitHub Actions, `action: screenshots`. App Store Connect requires the 6.3" size (1206 × 2622) and scales it to the others: upload copies resized to 1206 × 2622, saved as PNG without alpha.

1. Home: totals per month and per year, payments sorted by date
2. A subscription: next payment, monthly and yearly cost, upcoming payments
3. Editing: free trial and a reminder 2 days before
4. Home in Dark Mode
5. Cost breakdown by subscription

## Export compliance

`ITSAppUsesNonExemptEncryption = NO` is set in Info.plist.

## Style (keep the Expenses app different)

Warm paper background, a dark "receipt" summary card, tomato accent, monospaced amounts, date tiles in the subscription's colour; icon — a torn receipt with coloured rows on a tomato background. The future Expenses app should use another palette, font and layout (for example cool colours, charts first, a round icon).
