# Expenses: tracking an event or a day

Status: proposed, waiting for approval. Date: 25 December 2026.

## Goal

Keep the monthly budget, and also see what one occasion costs: a trip, a
wedding, Eid shopping, or a single day.

**Not included:** sharing costs with other people, budgets per category, and a
separate budget for every ordinary day.

## One idea: the event

An event has a name, dates and an optional budget. A single day is an event
that starts and ends on the same date, so there is only one thing to learn.

```
New event
  Name       Cox's Bazar trip
  When       ( One day )  ( Several days )    5 Jan to 8 Jan
  Budget     ৳ 15,000                         optional
  [ ] Add to the month
                                    [ Save ]
```

- **Add to the month** starts off: an event's costs stay only in the event. It
  can be turned on in this form or on the event's page. (Changed after first
  use; it started on.)
- When the event is saved and expenses already exist on its dates, the app asks
  once whether to add them. The default is **No**.

## Adding an expense to an event

No extra work while an event is running: the add window already has it chosen.

```
Event    ( None )  ( Cox's Bazar trip )
```

- The row appears only if there is an event that is running, coming up, or
  ended in the last 7 days.
- With two running events, the one that started last is chosen.
- The choice follows the date: an expense dated outside the event is not put in
  it unless you choose it.

## Events screen

The Expenses tab gets a switch at the top: **Month | Events**.

```
Running
  Cox's Bazar trip          5 to 8 Jan
  ৳6,400 of ৳15,000         ████████░░░░░░░░░░   ৳8,600 left
Coming up
  Eid shopping              budget ৳10,000
Past
  Friend's wedding          ৳3,500
                                               (+) New event
```

Tapping an event shows its total, budget, categories and entries, with a **+**
that adds to it. Events can be edited or deleted. **Deleting an event keeps its
expenses**; they only stop belonging to it.

The budget bar works like the monthly one: amber at 80%, red when over, and the
amount left or over is always written.

## Looking at one day

A calendar button at the top of the Month view opens any date: its total, its
entries, and **+** to add an expense for that date. No setup is needed.

## Home

While an event is running, the spending card shows one more line, such as
"Cox's Bazar trip: ৳8,600 left". Tapping it opens the event.

## How the monthly figures behave

"Spent" for a month is what counts toward its budget. Money in events that are
not counted is written under it, such as "Plus ৳40,000 in events", so nothing
is hidden.

## Data and safety

- Database version 4 adds an `events` table and an optional `event_id` on each
  expense. Existing expenses belong to no event.
- Events are never deleted automatically.
- Export and Import include events and which expenses belong to them. Older
  backup files still import.
- No new package and no new permission.

## Approaches considered

| Approach | Trade-off | Decision |
| --- | --- | --- |
| Events with dates and a budget | One idea covers trips and single days | Chosen |
| Separate daily budgets and event budgets | Two things to set up and understand | Not chosen |
| Tags on expenses | Flexible, but no budget or dates, and easy to mistype | Not chosen |

## Done when

- An expense added during an event goes into it without an extra tap.
- Event totals and budgets stay right after add, edit and delete.
- Turning off "Count in the monthly budget" changes the month's figures only.
- Deleting an event keeps every expense.
- Installing the update keeps all existing data, and Export then Import brings
  events back.
- All tests and the analyzer pass, and you have used it on your phone.

## Build order

1. Database upgrade, with a test that old data survives.
2. Event totals and the monthly rules, with tests.
3. New event form and Events screen.
4. Event choice in the add window, and the day view.
5. Home line, export and import.
6. Release build and check on the phone.
