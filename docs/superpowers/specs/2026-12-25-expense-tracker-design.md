# Expense tracker

Status: proposed, waiting for approval. Date: 25 December 2026.

## Goal

Record daily spending in a few seconds and see where the money goes. It has to
be quick enough to use every day.

**Not included:** income, savings, loans, bank, bKash or SMS reading, charts
beyond simple bars, and custom categories. These can be added later.

This adds to the original build plan, which has no expense tracking.

## Adding an expense

Tap **+** (on the Expenses tab, or the **Add expense** button on Home).

```
Add expense
  Recent:  [Rickshaw ৳60] [Lunch ৳180] [Egg ৳12]
  Price       ৳ _            number keypad opens here
  Quantity    [ − ]  1  [ + ]
  Total       ৳0
  Item        (optional)
  Category    Food  Transport  Bills  Shopping  Health
              Education  Family  Charity  Other
  Date        Today  Yesterday  Pick a date
                    [ Save and add next ]   [ Save ]
```

- The least typing is: price, then Save.
- **Recent** fills item, price and category from something entered before.
- The category starts on the one used last.
- **Quantity** starts at 1. It can be typed as a decimal, such as 0.5 for half a
  kilo. The total is price times quantity and is shown before saving.
- **Save and add next** keeps the window open, keeps the date and category, and
  shows how much has been added so far.
- Price and quantity must be more than zero. A message says what is wrong.

## Expenses screen

```
Expenses              <  December 2026  >
Spent ৳12,450 of ৳20,000
████████████░░░░░░░    ৳7,550 left
Today ৳240

Food        ৳5,200  ████████
Bills       ৳3,400  █████
Transport   ৳2,100  ███
Shopping    ৳1,750  ██

Today                              ৳240
  Egg, 4 × ৳12          Food        ৳48
  Lunch                 Food       ৳132
  Rickshaw              Transport   ৳60
Yesterday                          ৳410
                                     (+)
```

- Entries are grouped by day, each with its total.
- Tap an entry to edit it. Delete asks first.
- Tap a category to see only its entries.
- The arrows show earlier months.
- With nothing yet: "No expenses yet. Tap + to add your first."

## Budget

Optional, one amount for each month. Tap the summary to set or remove it. It
carries over to the next month until changed. The bar turns amber at 80% and
red when over, and the text always says the amount left or over, so the colour
is never the only sign. Without a budget, only the amount spent is shown.

## Money format

Taka with lakh grouping, such as ৳1,00,000. Paisa are shown only when not zero.
Amounts are stored as whole paisa, so totals have no rounding errors.

## Home and navigation

- Home gets one compact card: "Spent today ৳240. This month ৳12,450", with an
  **Add expense** button.
- The bottom bar becomes Home, Prayers, Tasks, Reminders, Expenses.
- **Settings** moves to a gear button at the top of Home.

## Data and safety

- Database version 3 adds an `expenses` table: `id`, `item`, `category`,
  `price_paisa`, `quantity_hundredths`, `spent_on` (`YYYY-MM-DD`) and
  `created_at`.
- Expenses are never deleted automatically.
- Export and Import include expenses and the budget. Two identical purchases on
  one day are both kept, because entries are told apart by when they were added.
  Older backup files still import.
- No new package and no new permission.

## Approaches considered

| Approach | Trade-off | Decision |
| --- | --- | --- |
| Own Expenses tab | One tap away; Settings has to move | Chosen |
| Expenses inside Home | Home gets long and hard to scan | Not chosen |
| Full accounts app (income, wallets) | Much more to fill in every day | Not chosen |

## Done when

- A price alone can be saved in two taps plus typing.
- Day, month, category and budget figures stay right after add, edit and delete,
  including decimal quantities and month ends.
- Installing the update keeps all existing data.
- Export then import brings every expense back, with no duplicates.
- The five tab names fit on your phone.
- All tests and the analyzer pass, and you have used it on your phone.

## Build order

1. Database upgrade, with a test that old data survives.
2. Money and totals, with tests.
3. Add and edit window.
4. Expenses screen and budget.
5. Home card, tab bar and Settings button.
6. Export and import.
7. Release build and check on the phone.
