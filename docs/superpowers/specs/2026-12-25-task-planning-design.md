# Task planning: today, week, month and later

Status: proposed, waiting for approval. Date: 25 December 2026.

## Goal

Let a task be planned for a day, a week or a month, so that the list shows what
needs doing now and keeps the rest out of the way.

**Not included:** clock times, notifications, repeating tasks and priorities.
Reminders already cover times and repeats.

This changes the original build plan, where tasks have no date.

## Choosing when

The add and edit windows offer one choice under the title:

| Choice | Due date |
| --- | --- |
| Today | Today |
| Tomorrow | Tomorrow |
| This week | The coming Friday (the week runs Saturday to Friday) |
| This month | The last day of this month |
| Choose month | The last day of a later month, for example March 2027 |
| Pick a date | Any day from today on |
| No date | None: do it whenever |

A new task starts on **Today**.

## Sections

Where a task is listed depends only on its due date and today's date. The first
line that matches wins. An empty section is hidden.

| Section | Due date |
| --- | --- |
| Overdue | Before today |
| Today | Today |
| Tomorrow | Tomorrow |
| This week | Up to the coming Friday |
| This month | Up to the end of this month |
| Later | After that, grouped by month, nearest first |
| No date | None |

Finished tasks are listed last, under **Done**. Inside a section the earliest
due date comes first.

Each task shows what was chosen, for example "Due Fri 8 Jan" or "Due March
2027".

## Rules

- A task moves up by itself as its date comes closer. On the last day of its
  week or month it is listed under Today.
- An unfinished task is never deleted and its date never changes by itself.
  After the date it becomes Overdue.
- An overdue task has a **Move to today** button. It can also be edited to any
  other choice.
- Finished tasks are still deleted 3 days after they are finished.

## Home

The Tasks card shows Overdue, Today and No date, plus tasks finished today.
Upcoming tasks are summed up in one line, such as "3 more planned".

## Data and safety

- Database version 2 adds two optional columns to `todos`: `due_date`
  (`YYYY-MM-DD`) and `period` (`day`, `week` or `month`). Both empty means
  No date.
- Existing tasks are kept as they are, with no date, and stay visible on Home.
- Export includes the two new values. Backups made before this change still
  import.
- No new package and no new permission.

## Approaches considered

| Approach | Trade-off | Decision |
| --- | --- | --- |
| One list with sections | Everything visible without extra taps | Chosen |
| Filter buttons (Today, Week, Month) | Shorter screens, but tasks are easy to miss | Not chosen |
| Calendar view | Much more work and more than tasks need | Not chosen |

## Done when

- Each choice puts the task in the right section, including on a Friday and at
  month and year ends.
- An unfinished task from yesterday shows as Overdue, and Move to today works.
- Installing the update keeps the existing tasks.
- Export then import keeps each task's due date.
- All tests and the analyzer pass, and you have checked it on your phone.

## Build order

1. Database upgrade, with a test that old tasks survive.
2. Due dates and section rules, with tests.
3. Add and edit choices, then the Tasks screen.
4. Home card.
5. Export and import.
6. Release build and check on the phone.
