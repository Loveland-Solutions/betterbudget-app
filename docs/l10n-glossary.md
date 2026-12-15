# Mongolian glossary

The words the Mongolian interface uses for BetterBudget's ideas, so every screen says
the same thing the same way. Chosen to match what Mongolian banks (TDB, Khan, Golomt)
show in their apps and statements. A native speaker checks these first; when one
changes here, change it everywhere in `app/lib/l10n/app_mn.arb`.

## Tone

- Buttons and menu items: the verbal noun (`Хадгалах`, `Устгах`, `Нэмэх`), the way
  bank apps label buttons.
- Confirmations of something done (toasts): past tense, short (`Хадгаллаа`,
  `Устгалаа`).
- Talking to the user: polite `та`, only where English says "you". No `уу/үү`
  pleading on every line. Keep it as plain and specific as the English.
- Numbers, ₮ amounts, dates in rows (`09.30`, `2026.09.30`) and shortcuts (⌘Z) stay
  as they are.
- Dates inside sentences: `9-р сарын 30`, with year `2026 оны 9-р сарын 30`
  (`sayDate` / `sayFullDate` in `lib/ui/language.dart`).
- Mongolian nouns don't take a plural after a number: `3 гүйлгээ`, `1 гүйлгээ`.

## Words

| English | Монгол | Notes |
|---|---|---|
| ledger | дэвтэр | the whole file of accounts; "new ledger" = шинэ дэвтэр |
| account | данс | |
| all accounts | бүх данс | |
| transaction | гүйлгээ | |
| payee | харилцагч | who the money went to or came from |
| category | ангилал | |
| safety net | аюулгүйн нөөц | Savings step 1 and its built-in category; not яаралтай үеийн нөөц |
| memo | тэмдэглэл | |
| amount | дүн | |
| balance | үлдэгдэл | |
| balance after / owed after | үлдэх дүн / үлдэх өр | "дараах" reads as "the one below" |
| cleared | баталгаажсан | the bank has it |
| uncleared / pending | хүлээгдэж буй | banks show pending this way |
| reconcile | тулгах | reconciled = тулгасан; "Never reconciled" = Тулгаж байгаагүй |
| statement date | хуулгын огноо | |
| bank balance | банкны үлдэгдэл | |
| off by | зөрүү | |
| budget | төсөв | |
| spending | зарлага | |
| income | орлого | Also the name of the app's one income category, "Income" / "Орлого" (rule 30) |
| transfer | шилжүүлэг in sentences; the category reads "Данс хооронд" | banks call any payment to a person шилжүүлэг |
| opening balance | эхний үлдэгдэл | |
| scheduled | товлосон | a future bill or income |
| bill | төлбөр | |
| forecast | төсөөлөл | таамаг sounds like a guess |
| until next income | дараагийн орлого хүртэл | |
| pay, paycheck | цалин | |
| payday | цалингийн өдөр | |
| pay period | цалингийн үе | |
| twice a month | сард хоёр удаа | |
| savings | хуримтлал | the Savings section and savings goals |
| savings account | хадгаламж | |
| checking account | харилцах данс | |
| credit card | кредит карт | |
| loan | зээл | student loan = оюутны зээл |
| owed / you owe | өр / таны өр | |
| paid off | төлж дууссан | |
| paid in full | бүрэн төлсөн | |
| cash | бэлэн мөнгө | |
| net worth | цэвэр хөрөнгө | |
| split | хуваасан | a split transaction = хуваасан гүйлгээ |
| backup (a copy) | нөөц хуулбар | "back up" = нөөцлөх |
| the daily copy | өдөр бүрийн хуулбар | |
| restore | сэргээх | |
| recovery key | сэргээх түлхүүр | |
| encrypted | шифрлэсэн | |
| security | аюулгүй байдал | |
| settings | тохиргоо | |
| appearance | харагдах байдал | light = цайвар, dark = бараан |
| language | хэл | |
| undo / redo | буцаах / дахин хийх | "Nothing to undo" = Буцаах зүйл алга |
| save | хадгалах | |
| cancel | болих | |
| confirm | батлах, except a scheduled row: бүртгэх | батлах sounds like баталгаажсан (cleared) |
| continue | үргэлжлүүлэх | |
| delete | устгах | |
| edit | засах | |
| rename | нэр солих | |
| add | нэмэх | |
| show / hide | харуулах / нуух | |
| archive | архивлах | archived = архивласан |
| today / yesterday | өнөөдөр / өчигдөр | |
| month | сар | months are numbered: 9-р сар |
| date | огноо | |
| from / to | -аас / руу | build whole sentences; don't glue pieces |
| row | мөр | |
| currency | валют | ₮ Төгрөг, $ Доллар |
| import (a bank file) | файлаас оруулах | button "Файлаас оруулах…"; done = орууллаа |
| not categorized | ангилаагүй | the category imported rows wait in |
| sidebar | хажуугийн цэс | |
| back up to… / restore from… | нөөцлөх… / нөөцөөс сэргээх… | |
| version (of the app) | хувилбар | Settings: "Хувилбар 0.1.0 (134)" |
| daily copy | өдрийн хуулбар | |
| working (balance) | үлдэгдэл | never "боломжит": that's the bank's available balance, which the app tells people not to type |
| adjustment | залруулга | from a reconcile |
| lock / locked | түгжих / түгжээтэй | |
| move to (another account) | өөр данс руу | not шилжүүлэг, which is a transfer |
| categorize | ангилах | |
| bulk actions | бөөнөөр | the button over the register for every ticked row (#776); short, so the filter tabs keep their size |
| filed under {category} | {category} гэж ангиллаа | the popup after a category is picked; «гэж» takes any name without a case ending |
| off by / matches | зөрүү / таарч байна | reconcile |
| runs out | мөнгө дуусна | |
| below zero | хасахад орсон | |
| in credit (card) | илүү төлөлт | |
| card charge / card payment | зарлага / төлөлт | |
| expenses | зардал | "a month of expenses" = нэг сарын зардал |
| emergency fund | яаралтай үеийн нөөц | |
| debt to pay off (Savings step 2) | төлж дуусгах өр | every card and loan but the mortgage; was "consumer debt" |
| mortgage | орон сууцны зээл | |
| skipped for now (a step) | хойшлуулах | was "set aside" in English until 2026-10-26: that is the word for money |
| estimate | тооцоолсон дүн | |
| at least | багадаа | |
| lowest balance | доод үлдэгдэл | "хамгийн бага ₮X" reads as "at least ₮X" |
| cards and loans (sidebar group) | карт, зээл | |
| weekend | амралтын өдөр | |
| employer | ажил олгогч | |
| (deleted) | (устгасан) | after an account name |
| Budget by | төсвийн үе: сараар / цалингийн үеэр | |
| assigned (a budget amount) | хуваарилсан | column title; to assign = хуваарилах |
| spent / left | зарцуулсан / үлдсэн | the budget's other two columns |
| not assigned to a category | ангилалд хуваарилаагүй | the budget's top line |
| income (a period's) | орлого | The Budget page's line reads "Income: …"; not "came in" (owner, 2026-10-03) |
| from before | өмнөөс | what a category carried in |
| plan (a category's) | төлөвлөгөө | what the category is for and how much goes in each period |
| due (a bill's date) | төлөх өдөр | "{amount}, төлөх өдөр: {date}": the date never takes a case ending |
| short (behind on a bill) | дутуу | gold, after the plan's note |
| on track | хэвийн явж байна | |
| carries over / doesn't | шилжинэ / шилжихгүй | what's left at a period's end |
| goal | зорилго | an amount by a date |
| accounts a category uses | ангиллын ашиглах данснууд | the checklist under Currency and accounts… |
| set aside (money in a category) | хуваарилсан | the same word as assigned; "хойшлуулах" is a Savings step set aside |

## Word forms

- A case ending is never glued to a placeholder: the ending depends on the word or
  number (`2-т`, `16-нд`). A fixed word carries it instead: `{account} дансанд`,
  `{name} ангилалд`, `Мөнгө дуусах өдөр: {date}`.
- Days of the month take `-нд`/`-т` through the `startDayOn` message (`25-нд`, `2-т`).

## To check first

- The course title «Өөртөө найдах чадварын төлөө хувийн санхүү» is a guess; use the
  official Mongolian title of "Personal Finances for Self-Reliance".
- «{amount} хэтэрсэн байна» and «Илүү төлөлт {amount}» (cards).
- The transfer rows: `Khan Savings данс руу` / `данснаас`.
- Reconcile labels, which sit in a narrow column.
- Pay days typed into a box: «Сар бүрийн [__]-нд» attaches an ending to whatever number is
  typed (2-т, 16-нд).
- «Харилцагч» for payee: banks mostly use it for "customer"; «Хэнд, хэнээс» is the
  alternative for the column header.
