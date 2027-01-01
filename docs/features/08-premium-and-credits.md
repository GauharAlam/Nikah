# 8. Premium, credits and invites

What is free, what is paid, and how money is checked.

---

## Free and Premium

| | Free | Premium |
|---|---|---|
| Profiles to open | 15 in total (`freeProfileLimit`) | All |
| Proposals a day | 5 | No limit |
| Proposals waiting at one time | 15 | No limit |
| Education, work and place filters | No | Yes |
| Who visited you | The number only | Names |
| Contact credits a month | 30 | 60 |
| Conversations at one time | **4** | **4** |

Two things are the same for everyone, on purpose: the 4 conversations, and how the app chooses who to show.
Nobody can pay to be shown more.

**The Premium mark.** A Premium member has a gold Premium mark on their profile: on the Today card, next
to the name on the full profile, and on their own Me card. Everyone sees it. The card says only
`premium: true`; the end date stays private. The server keeps `premiumUntil` on the profile in step with
the account on every purchase, renewal, refund and admin grant. Members who were Premium before this
change were copied over once on 18 December 2026 (one member), so they have the mark too.

Free limits are admin settings, so the live numbers can be different. See [SETTINGS.md](../SETTINGS.md).

## Contact credits

One credit asks one person for their number.

- Every member gets monthly credits (`monthlyContactCredits`, 30). They do not add up from month to month.
- **Premium members get more** each month (`premiumMonthlyContactCredits`, 60). If the team ever sets it
  lower than the free number, Premium members get the free number.
- Bought and earned credits **never expire**. They are used only after the monthly ones.
- A credit comes back when the request is declined, expires, or is closed by a block.

## Credit wallet

**Where.** Me → Credit wallet, or Membership → Open wallet.

**What it shows**
- The credits the member can use now, and how they split: this month's (for example 28 / 30, renews on
  the 1st) and bought (never expire).
- For a Premium member, their bonus ("60 credits every month instead of 30"). For a free member, what
  Premium would add, with a link to the plans.
- **History**, newest first: credits bought, refunded by Google, given by the team, earned from invites,
  used to ask someone for their number, and given back when they did not share. Each line says which
  balance moved.
- Buy more opens the plans.

**How.** The page asks the server once (`walletHistory`). The server builds the history from
`creditLedger` and the member's own `contactRequests`, so a credit used and given back shows as two lines.
The balances come in the same answer, so they always agree with the history. Nobody else's wallet can be
read.

## Products

| Product ID | What it gives |
|---|---|
| `nikah_weekly`, `nikah_monthly`, `nikah_quarterly` | Premium |
| `nikah_credit_single` | 1 contact credit |
| `nikah_credits_small` | 5 contact credits |
| `nikah_daily_intro_boost` | 5 more proposals today |
| `nikah_pending_limit_boost` | 10 more waiting proposals for 30 days |
| `nikah_unlock_profile` | 5 more profiles to open |

**Prices are only in the Play Console.** The app reads them from Google Play. No price is written in our
code. The team can hide a product or change what it gives on the admin website → Products and universities.

Plans show only when the app was installed from Google Play. Any other copy says so and shows no price.

## How a payment works

```mermaid
sequenceDiagram
  participant P as Phone
  participant G as Google Play
  participant S as Our server
  P->>G: Buy
  G-->>P: Purchase token
  P->>S: validatePurchase(token)
  S->>G: Is this token real and paid?
  G-->>S: Yes
  S->>S: Save the purchase, give Premium or credits
  S-->>P: Done
```

**Rules**
- **The phone is never trusted.** Only the server gives Premium or credits, after asking Google.
- Each purchase is given once. Sending the same token again does nothing.
- A refund takes back what was given. Google tells the server by itself (`onPlayNotification`).
- If Google is slow, the app says "Waiting for Google Play to confirm your payment".
- A member can see their purchases and restore them.

**Not finished.** There is no Play Console account yet, so real payments have never been tested. Apple
payments are off (`APPLE_BILLING=false`). See [OPEN_ITEMS.md](../OPEN_ITEMS.md).

**Code**

| Part | File |
|---|---|
| Membership page (opens from Me) | [premium_screen.dart](../../lib/screens/premium_screen.dart) |
| Credit wallet | [wallet_screen.dart](../../lib/screens/wallet_screen.dart), [wallet.dart](../../lib/models/wallet.dart), `walletHistory` in [purchases.ts](../../functions/src/purchases.ts) |
| Plans page | [plans_screen.dart](../../lib/screens/plans_screen.dart) |
| "You have used your free …" sheets | [upsell_sheet.dart](../../lib/widgets/upsell_sheet.dart) |
| Reading plans from Play | [plan_options.dart](../../lib/services/plan_options.dart), [purchase_service.dart](../../lib/services/purchase_service.dart) |
| Checking a purchase | [purchases.ts](../../functions/src/purchases.ts) |
| Talking to Google and Apple | [stores.ts](../../functions/src/stores.ts) |
| The product list | `DEFAULT_PRODUCTS` in [rules.ts](../../functions/src/rules.ts), until an admin saves a list on the website |

**To add a product:** create it in the Play Console, then add the same ID on the admin website → Products and
universities. The app and the server read that list, so no new build or deploy is needed. Only a new *kind* of
product (something the server cannot give yet) needs code. Test with the emulator first, where a fake store is used.

## Refer and earn

**What it is.** A member invites a friend. When the friend's profile is **approved by our team**, both get
credits.

| | Default | Setting |
|---|---|---|
| For the member, for each friend | 2 credits | `inviteRewardCredits` |
| The most a member can earn | 10 credits | `inviteRewardCap` |
| For the friend | 2 credits | `inviteFriendCredits` |

**How it works**
1. The member opens Me → Refer and earn. They get a 6-letter code and a link, such as
   `https://nikah-prod.web.app/ref/ABC123`.
2. The friend opens the link. The page shows the code and how to get the app.
3. The friend types the code in the last step of their profile.
4. After a reviewer approves that profile, the credits are added.

Paying only after approval stops fake accounts from earning credits. The page shows friends approved, friends
waiting, and credits earned. `featureInvites` turns the whole feature off.

**Code.** [invite_screen.dart](../../lib/screens/invite_screen.dart),
[invites.ts](../../functions/src/invites.ts), the web page [ref.html](../../public/ref.html).
