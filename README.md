# ChurchFlow

A simple church management system I built with Bash + PostgreSQL.

I made it because most church records are still in notebooks or scattered Excel sheets. Names get duplicated, attendance gets lost and nobody can quickly answer "who gave what?" or "who is in Choir?"

ChurchFlow fixes that with a simple terminal menu. No website, no setup headache — just run it and pick an option.

## What it can do

- **Members:** Add, view, search, update, and delete members
- **Attendance:** Record who came for a service, by date
- **Tithes & Offerings:** Record giving per member, with type and amount
- **Prayer Requests:** Log requests and mark them answered / pending
- **Events:** Create and list church events
- **Departments:** Create departments like Choir, Ushering, Media, and assign members to them. One member can be in many departments.

## Tech used

- Bash — for the menu and user input
- PostgreSQL — for the database
- `psql` — to talk to the database from Bash

## How the database is set up

-- members (member_id, member_fullname, contact info)
-- attendance (member_id)
-- tithes_offerings (member_id)
-- prayer_requests (member_id)
-- member_department (member_id, department_id)
-- many-to-manydepartments (department_id, name)

**What I learned building this**
How to design tables with PRIMARY KEY, FOREIGN KEY, UNIQUE, and CHECK constraints
The difference between 1-to-many (member -> tithes) and many-to-many (member <-> department)
Why ON DELETE CASCADE vs ON DELETE SET NULL matters
How to handle duplicate entries and invalid input in Bash
How to keep data clean before you even think about dashboards

**What changed in this update**
You can search by name
Names with hyphens and apostrophes work
Duplicate names are handled
Program is case insensitive
Bugs fixed

**What's next?**
Add a simple report: total tithes per month
Add search by name, not just by ID
Export members list to CSV
Add login / roles for admin vs usher
Create backups

**AUTHOR**
Moses Oluwadarasimi ADENIYI
  28whiskey
