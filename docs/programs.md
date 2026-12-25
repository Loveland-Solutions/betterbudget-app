# Changes from a program on this computer

A program running on the same computer as BetterBudget can read the ledger and ask the
open app to change the budget (#801). The app makes each change with the same code its
own buttons run, so every change works the way a click would, is copied to the phone
and the other computer in the usual way, and comes in as **one change with Undo and
Redo**. Nothing goes over a network.

It works only while **Settings → Programs on this computer → Take in changes from
programs on this computer** is on. That box is off at first, and each computer has its
own.

## The tool

`app/tool/betterbudget.dart` is a ready-made program. Run it from `app/`:

```
dart run tool/betterbudget.dart categories --key-file <file>
dart run tool/betterbudget.dart accounts   --key-file <file>
dart run tool/betterbudget.dart sql "SELECT …" --key-file <file>
dart run tool/betterbudget.dart send request.json --key-file <file>
dart run tool/betterbudget.dart history <shared folder> --key-file <file>
```

- `--key-file` is a file holding the ledger's recovery key. Without it, the tool asks for
  the key and doesn't show it as it's typed. The tool keeps the key only while it runs.
  To make a key file that only you can read, without the key appearing on screen:
  `read -rs "K?Recovery key: " && printf %s "$K" > key && chmod 600 key && unset K`.
  Delete it when you're done.
- `--folder` is the app's own folder, the one `Ledger.betterbudget` is in. On a Mac
  the default is the App Store app's folder:
  `~/Library/Containers/com.lovelandsolutions.betterbudget/Data/Library/Application Support/com.lovelandsolutions.betterbudget`.
- `categories`, `accounts` and `sql` read a copy of the ledger, made in the system's
  temporary folder and deleted afterwards. The app's own file is never opened. Each
  prints JSON rows: `categories` gives each category's id and name, the account it's
  paid from (`paid_from`), and its plan as the table `category_plans` stores it.
- `send` puts a request into the Programs folder, waits up to `--wait` seconds (30)
  for the app's answer, and prints it. It exits 0 when the changes went in, 1 when they
  didn't, and 2 when there was no answer. With no answer, the request is taken back.
- `history` says why a computer's change file has grown (#865): for each device's file in
  the shared folder, its size, when it was written and how far it has read the others,
  and for the largest, how many changes it holds by day and table. It prints counts and
  sizes, and no row's contents, and writes nothing in the folder.

## How a request reaches the app

A program can write the files itself. They are:

- **The request:** `<name>.betterbudget-changes` in the folder `Programs` beside
  `Ledger.betterbudget`. It's a SQLite3 Multiple Ciphers database, encrypted the way the
  ledger is (`cipher = 'sqlcipher'`, `legacy = 4`, and the raw key from the recovery
  key, as in `lib/data/recovery_key.dart` and `lib/data/cipher.dart`). It holds one
  table, `request (json TEXT)`, with one row. Write it under another name, then rename
  it into place. Names starting with the time keep requests in order.
- **The answer:** `<name>.betterbudget-result`, plain JSON, written once the app has
  dealt with the request. The request file is removed then.
  `{"status": "done", "request": "<id>"}`, or
  `{"status": "failed", "change": 2, "reason": "…", "request": "<id>"}`.
  `change` counts from 1 and is left out when the whole file is the problem. A reason
  never holds an amount or a name.

Before the app changes anything, it renames the request to
`<name>.betterbudget-taking`, so a program can't take it back halfway. The tool takes a
request back by renaming it. If that rename fails, the app has the request, and the tool
waits for its answer. If the app closes partway through a request, its next start answers
it as failed ("some of its changes may be in the budget") and says the same on screen.

A file that doesn't open with the ledger's key is answered as failed, and nothing
changes. The app takes one request at a time, while nothing else is under way: no
restore or reconcile in progress, setup finished, and no message showing. Its look
comes every 2 seconds.

## What a request holds

```json
{
  "version": 1,
  "program": "Claude",
  "id": "any text of the program's",
  "note": "Internet added at ₮50,000 a month, and the gym skipped in January.",
  "changes": [ … ]
}
```

- `program` is the name the app gives in its message: "Changes from Claude are in."
- `note` is optional, a sentence shown under that message and kept with its Undo.
  Under it, the message lists what the app did, one line for each change, as a click
  would have said it. That is where the person can catch a mistake.
- `id` is optional and comes back in the answer.

The changes go in order. If one can't be made, the ones before it are taken back and
the answer says which one failed and why: **a request goes in whole or not at all.**

**Amounts** are whole numbers in the currency's smallest unit, as the ledger stores
them: ₮50,000 is `5000000` (two decimal places for tugrik and dollars). **Dates** are
`YYYY-MM-DD`. **Ids** are the ledger's, from `categories` or `accounts`. They are 64-bit
numbers, so a program whose JSON rounds big numbers should write them as strings of
digits (`"1884912250098972658"`). A category made earlier in the same request is named
by its `ref` instead. A `ref` needs a letter in it. A category is found only in the
budget that's open, and never Income.

### `newCategory`: New category's Add

```json
{"do": "newCategory", "ref": "net", "name": "Internet", "currency": "MNT",
 "paidFrom": 123, "plan": { … }, "goal": false, "fund": false,
 "inMonthOfExpenses": true, "group": "Home", "note": "…"}
```

Only `name` is needed. It goes into the budget that's open. `currency` is a code, MNT
when left out. Without `paidFrom`, the category is paid from the account pay goes into
in that currency. `goal` shows it as a savings goal on Savings, `fund` makes it a Cost
that comes up with no amount set, and `inMonthOfExpenses` (true unless said) counts it
in Savings' month of expenses. If a category or account already has the name, the
request fails.

### `editCategory`: a category's Edit, saved

```json
{"do": "editCategory", "category": 123, "name": "…", "paidFrom": 456,
 "plan": { … }, "group": "…", "note": "…"}
```

What's given changes, and the rest stays as it is, inside the plan too: `"plan":
{"amount": 7000000}` changes the amount and keeps the dates, the end and the Just-for
months. `"plan": null` takes the plan away.

### `justFor`: Edit's "Just for December"

```json
{"do": "justFor", "category": 123, "date": "2026-12-01", "amount": 0}
```

What a plan with an amount each period asks for in the budget period that `date` is
in: `0` skips that period, and `null` puts the plan's own amount back.

### `skipBill`: a bill's Skip switch in a Recurring payment's Edit

```json
{"do": "skipBill", "category": 123, "date": "2026-12-25", "skip": true}
```

`date` must be one of the plan's payment days. `"skip": false` brings a skipped payment
back.

### `assign`: Assigned on the Budget page

```json
{"do": "assign", "category": 123, "date": "2026-12-18", "amount": 5000000, "was": 4000000}
```

What the category has assigned in the budget period `date` is in, as typed in its
Assigned box. It replaces what was there. `was`, optional, is what the program read
there. If Assigned isn't that any more, the person changed it since, and the request
fails, so nothing is written over their change.

### A plan

As the phone's file writes one (`planToJson` in `lib/data/phone_inbox.dart`):

| Field | |
|---|---|
| `kind` | `each` (an amount each period: groceries, a cost that comes up) or `byDate` (an amount by a date: a bill, a goal) |
| `amount` | each period's amount, or the amount wanted by the date |
| `start` | the day the plan starts: an `each` plan asks nothing in a period that ends before it, and the whole amount in the period it falls in |
| `due` | `byDate`: the first payment's date |
| `everyMonths`, `everyDays`, `onDates` (`[[month, day], …]`), `monthDays` (two days of a month), `weekdays`, `nth` and `nthWeekday` | how a `byDate` plan repeats; none for once |
| `payScheduleId`, `daysAfterPay` | a payment tied to a regular income |
| `weekend` | `before`, `after` or `keep`: a payment that falls on a weekend |
| `endDate`, `endCount` | when it stops repeating |
| `rollover` | whether what's left carries into the next period (true unless said) |
| `spentEach` | whether the money goes out within each period (true unless said) |
| `upTo` | a cap on what carries over |
| `paidFrom` | the account a bill is paid from |
| `once` | `{"2026-12-01": 0}`: an `each` plan's own amount for the budget period that day is in |

The `category_plans` table that `categories` prints has the same answers under the
table's column names (`amount_minor`, `every_months` and so on).
