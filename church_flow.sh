#!/bin/bash
DB="churchflow"

# Escape fro SQL string + LIKE pattern

escape() {
	printf "%s" "$1" | sed "s/'/''/g"
}
escape_like() {
	printf "%s" "$1" | sed -e 's/\\/\\\\/g' -e 's/%/\\%/g' -e 's/_/\\_/g' -e 's/-/\\-/g' -e "s/'/''/g"
}

# Asks for a name & returns member ID
get_member_ID_by_name() {
	local search_name="$1"
	local safe_name=$(escape_like "$search_name")
	# 1. Find EXACT match first
	local count=$(psql -U postgres -h localhost -d "$DB" -t -A -c \ "SELECT COUNT(*) FROM members WHERE LOWER(TRIM(member_fullname)) = LOWER(TRIM('$safe_name'));")

	# 2. Find PARTIAL match with LIKE
	if [ "$count" -eq 0 ]; then
		count=$(psql -U postgres -h localhost -d "$DB" -t -A -c \ "SELECT COUNT(*) FROM members WHERE LOWER(member_fullname) LIKE LOWER('%$safe_name%') ESCAPE '\';")
	fi

	# 3. If NOT FOUND
	if [ "$count" -eq 0 ]; then
		echo "" >&2
		return 1
	fi

	# 4. If DUPLICATES EXIST, show list & ask for ID
	if [ "$count" -gt 1 ]; then
		echo "Found $count members matching '$search_name':" >&2 
		psql -U postgres -h localhost -d "$DB" -c \
		"SELECT member_id, member_fullname, contact_info FROM members WHERE LOWER(member_fullname) LIKE LOWER('%$safe_name%') ESCAPE '\' ORDER BY member_fullname;" >&2
		echo "" >&2
		read -r -p "Duplicates found. Enter the correct Member ID: " chosen_id >&2
		if [ "$chosen_id" = "0" ] || [ -z "$chosen_id" ]; then
			echo "" >&2
			return 1
		fi
		echo "$chosen_id"
		return 0
	fi

	# 5. Exactly ONE match
	local exact_id=$(psql -U postgres -h localhost -d "$DB" -t -A -c \ "SELECT member_id FROM members WHERE LOWER(TRIM(member_fullname)) = LOWER(TRIM('$safe_name'));")
	if [ -n "$exact_id" ]; then
		echo "$exact_id"
	else
		psql -U postgres -h localhost -d "$DB" -t -A -c \
		"SELECT member_id FROM members WHERE LOWER(member_fullname) LIKE LOWER('%$safe_name%') ESCAPE '\';"
	fi
}
# ====== MEMBERS ======
add_member() {
	read -r -p "Enter your fullname: " fullname
	read -r -p "Enter your contact info: " contact
	read -r -p "Enter your gender: " gender
	if [[ -z "$fullname" || -z "$contact" || -z "$gender" ]]; then
		echo "Fields cannot be left empty."
		return
	fi
	fullname_esc=$(escape "$fullname")
	contact_esc=$(escape "$contact")
	gender_esc=$(escape "$gender")
	if psql -U postgres -h localhost -d "$DB" -c "INSERT INTO members (member_fullname, contact_info, gender) VALUES ('$fullname_esc', '$contact_esc', '$gender_esc');" ;then
		echo "Member added successfully!"
	else
		echo "Failed to add member"
	fi
}

delete_member() {
	read -r -p "Enter member name to delete: " member_name
	member_id=$(get_member_ID_by_name "$member_name")
	if [ -z "$member_id" ]; then
		echo "Member not found: $member_name"
		return
	fi
	# Show details of similar search
	echo ""
	echo "You are about to delete this member only: "
	psql -U postgres -h localhost -d "$DB" -c \ "SELECT member_id, member_fullname, contact_info, gender, status FROM members WHERE member_id = $member_id;"
	read -r -p "Are you sure you want to delete $member_name? (y/n): " confirm
	if [ "$confirm" != "y" ]; then
		echo :"Cancelled"
		return
	fi

	# Delete by ID
	psql -U postgres -h localhost -d "$DB" -c "DELETE FROM members WHERE member_id = $member_id;"
	echo "Member deleted. Other members with similar names were left intact"
	
	psql -U postgres -h localhost -d "$DB" -c \ "SELECT setval('members_member_id_seq', COALESCE((SELECT MAX(member_id) FROM members), 0));" > /dev/null
}
	

list_members() {
	psql -U postgres -h localhost -d "$DB" -c "SELECT * FROM members ORDER BY date_joined DESC;"
}

members_menu() {
	echo "=== Manage Members ==="
	echo "1. Add member"
	echo "2. List members"
	echo "3. Delete member"
	echo "0. Back"
	read -r -p "Choose: " choice
	case "$choice" in
		1) add_member ;;
		2) list_members ;;
		3) delete_member ;;
		0) return ;;
		*) echo "Invalid option: ";;
	esac
}
# ======= ATTENDANCE RECORD =======
record_attendance() {
	read -r -p "Enter member ID: " member_id
	read -r -p "Enter service date (YYYY-MM-DD) or press enter for today: " service_date
	read -r -p "Service type (Sunday/Wednesday/Friday): " service_type
	read -r -p " Status (Present/Absent/Late) or press enter for Present: " status
	if [[ -z "$service_date" ]]; then
		service_date=$(date +%F);
	fi
	if [[ -z "$status" ]]; then
		status="Present";
	fi

	service_type_esc=$(escape "$service_type")
	status_esc=$(escape "$status")

	if psql -U postgres -h localhost -d "$DB" -c "INSERT INTO attendance (member_id, service_date, service_type, status)
	VALUES ('$member_id', '$service_date', '$service_type_esc', '$status_esc');"; then
		echo "Member Attendance recorded"
	else
		echo "Failed, Check if Member_id exists"
	fi
}

attendance_menu() {
	while true; do
		echo "=== Record Attendance ==="
		echo "1. Mark attendance"
		echo "2. List attendance"
		echo "0. Back"
		read -r -p "Choose: " choice
		case "$choice" in
			1) record_attendance ;;
			2) psql -U postgres -h localhost -d "$DB" -c "SELECT a.service_date, a.service_type, m.member_fullname, a.status FROM attendance a JOIN members m ON m.member_id = a.member_id ORDER BY a.service_date DESC;";;
			0) break ;;
			*) echo "Invalid" ;;
		esac
	done
}
# ======= TITHES & OFFERINGS =======
record_offering() {
	read -r -p "Enter member ID: " member_id
	read -r -p "Amount: " amount
	read -r -p "Type (Tithe/Offering/Seed/Welfare/Thanksgiving): " otype
	read -r -p "Payment method (Cash/Bank Transfer/Cheque) or press Enter for Cash: " pmethod
	read -r -p "Currency or press Enter for NGN: " currency
	read -r -p "Service type (Sunday/Wednesday/Friday) or press Enter to skip: " service_type
	read -r -p "Notes (optional): " notes
	read -r -p "Recorded by: " recorded_by

	if [[ -z "$pmethod" ]]; then
		pmethod="Cash";
	fi

	if [[ -z "$currency" ]]; then
		currency="NGN";
	fi
	otype_esc=$(escape "$otype")
	pmethod_esc=$(escape "$pmethod")
	currency_esc=$(escape "$currency")
	service_type_esc=$(escape "$service_type")
	notes_esc=$(escape "$notes")
	recorded_by_esc=$(escape "$recorded_by")

	# service_type is nullable
	if [[ -z "$service_type" ]]; then
		service_sql="NULL"
	else
		service_sql="$service_type_esc"
	fi

	if psql -U postgres -h localhost -d "$DB" -c "INSERT INTO tithes_offerings (member_id, amount, currency, type, payment_method, service_type, notes, recorded_by)
	VALUES ('$member_id', '$amount', '$currency_esc', '$otype_esc', '$pmethod_esc', '$service_sql', '$notes_esc', '$recorded_by_esc');"; then
		echo "Offering recorded"
	else
		echo "Failed!"
	fi
}

tithes_menu() {
	while true; do
		echo "=== Record tithes & Offerings ==="
		echo "1. Record offering"
		echo "2. List offerings"
		echo "3. Total by member"
		echo "0. Back"
		read -r -p "Choose: " choice
		case "$choice" in
			1) record_offering ;;
			2) psql -U postgres -h localhost -d "$DB" -c "SELECT t.id, m.member_fullname, t.type, t.amount, t.currency, t.payment_method, t.payment_date FROM tithes_offerings t
			LEFT JOIN members m ON m.member_id = t.member_id ORDER BY t.payment_date DESC;" ;;
			3) psql -U postgres -h localhost -d "$DB" -c "SELECT m.member_fullname, SUM(t.amount) AS total FROM tithes_offerings t LEFT JOIN members m ON m.member_id = t.member_id GROUP BY m.member_fullname ORDER BY total DESC;" ;;
			0) break ;;
			*) echo "Invalid" ;;
		esac
	done
}

# ===== PRAYER REQUESTS =====
record_prayer() {
	read -r -p "Enter member ID (or Enter for anonymous): " member_id
	read -r -p "Prayer request: " request_text
	read -r -p "Category (Healing/Finance/Family/Marriage/Job/Academic/Salvation/Other): " category
	read -r -p "Priority (Normal/Urgent/Low) or Enter for Normal: " priority
	read -r -p "Confidential? (true/false) or Enter for true: " is_conf
	read -r -p "Anonymous? (true/false) or Enter for false: " is_anon
	read -r -p "Assigned to member ID (optional, Enter to skip): " assigned_to
	read -r -p "Follow-up date (YYYY-MM-DD) or Enter to skip: " follow_up

	if [[ -z "$priority" ]]; then 
		priority="Normal"; 
	fi

	if [[ -z "$is_conf" ]]; then 
		is_conf="true";
	fi

	if [[ -z "$is_anon" ]]; then
		is_anon="false"; 
	fi

	request_esc=$(escape "$request_text")
	category_esc=$(escape "$category")
	priority_esc=$(escape "$priority")

	# member_id is nullable - handle empty as NULL
	if [[ -z "$member_id" ]]; then
    	member_sql="NULL"
	else
    	member_sql="'$member_id'"
	fi

	if [[ -z "$assigned_to" ]]; then
    	assigned_sql="NULL"
	else
    	assigned_sql="'$assigned_to'"
	fi

	if [[ -z "$follow_up" ]]; then
    	follow_sql="NULL"
	else
    	follow_sql="'$follow_up'"
	fi

	if psql -U postgres -h localhost -d "$DB" -c "INSERT INTO prayer_requests (member_id, request_text, category, priority, is_confidential, is_anonymous, assigned_to, follow_up_date) VALUES ($member_sql, '$request_esc', '$category_esc', '$priority_esc', '$is_conf', '$is_anon', $assigned_sql, $follow_sql);"; then
    	echo "Prayer request recorded!"
	else
    	echo "Failed - check: request not empty, category is Healing/Finance/Family/Marriage/Job/Academic/Salvation/Other, priority is Normal/Urgent/Low"
	fi
}

prayer_menu() {
	while true; do
    	echo "=== Prayer Requests ==="
    	echo "1. Add prayer request"
    	echo "2. List prayer requests"
    	echo "3. List urgent only"
    	echo "4. Mark as Answered"
    	echo "0. Back"
    	read -r -p "Choose: " choice
    	case "$choice" in
			1) record_prayer ;;
      		2) psql -U postgres -h localhost -d "$DB" -c "SELECT p.id, m.member_fullname, p.category, p.priority, p.status, LEFT(p.request_text, 60) AS request FROM prayer_requests p LEFT JOIN members m ON m.member_id = p.member_id ORDER BY p.created_at DESC;" ;;
      		3) psql -U postgres -h localhost -d "$DB" -c "SELECT p.id, m.member_fullname, p.category, p.status, LEFT(p.request_text, 60) AS request FROM prayer_requests p LEFT JOIN members m ON m.member_id = p.member_id WHERE p.priority = 'Urgent' AND p.status != 'Answered' ORDER BY p.created_at DESC;" ;;
      		4) read -r -p "Enter prayer request ID to mark Answered: " pid; psql -U postgres -h localhost -d "$DB" -c "UPDATE prayer_requests SET status = 'Answered', updated_at = CURRENT_TIMESTAMP WHERE id = '$pid';" ;;
      		0) break ;;
      		*) echo "Invalid" ;;
    	esac
  	done
}

# ===== EVENTS =====
record_event() {
	read -r -p "Event title: " title
	read -r -p "Description: " description
	read -r -p "Event type (Service/Meeting/Outreach/Conference/Wedding/Burial/Special Program/Other): " etype
	read -r -p "Event date (YYYY-MM-DD): " event_date
	read -r -p "Start time (HH:MM): " start_time
	read -r -p "End time (HH:MM): " end_time
	read -r -p "Location or press Enter for Church Auditorium: " location
	read -r -p "Organizer member ID (option, press Enter to skip): " organizer_id
	read -r -p "Notes (optional): " notes

	if [[ -z "$locations" ]]; then
		location="Church Auditorium";
	fi
	title_esc=$(escape "$title")
	description_esc=$(escape "$description")
	etype_esc=$(escape "$etype")
	location_esc=$(escape "$location")
	notes_esc=$(escape "$notes")

	if [[ -z "$end_time" ]]; then
    	end_sql="NULL"
	else
    	end_sql="'$end_time'"
  	fi

	if [[ -z "$organizer_id" ]]; then
    	org_sql="NULL"
	else
    	org_sql="'$organizer_id'"
	fi

	if psql -U postgres -h localhost -d "$DB" -c "INSERT INTO events (title, description, event_type, event_date, start_time, end_time, location, organizer_id, notes) VALUES ('$title_esc', '$desc_esc', '$etype_esc', '$event_date', '$start_time', $end_sql, '$location_esc', $org_sql, '$notes_esc');"; then
    	echo "Event recorded!"
	else
    	echo "Failed - check: title not empty, event_type is Service/Outreach/Conference/Meeting/Wedding/Burial/Special Program/Other, date is YYYY-MM-DD, start time is HH:MM"
	fi
}

events_menu() {
	while true; do
		echo "=== Events ==="
    	echo "1. Add event"
    	echo "2. List upcoming events"
    	echo "3. List all events"
    	echo "4. Mark as Completed"
    	echo "5. Mark as Cancelled"
    	echo "0. Back"
    	read -r -p "Choose: " choice
    	case "$choice" in
      		1) record_event ;;
      		2) psql -U postgres -h localhost -d "$DB" -c "SELECT e.id, e.event_date, e.start_time, e.title, e.event_type, e.location, e.status FROM events e WHERE e.status IN ('Upcoming','Ongoing') ORDER BY e.event_date ASC;" ;;
      		3) psql -U postgres -h localhost -d "$DB" -c "SELECT e.id, e.event_date, e.start_time, e.title, e.event_type, e.location, e.status FROM events e ORDER BY e.event_date DESC;" ;;
      		4) read -r -p "Enter event ID to mark Completed: " eid; psql -U postgres -h localhost -d "$DB" -c "UPDATE events SET status = 'Completed' WHERE id = '$eid';" ;;
      		5) read -r -p "Enter event ID to mark Cancelled: " eid; psql -U postgres -h localhost -d "$DB" -c "UPDATE events SET status = 'Cancelled' WHERE id = '$eid';" ;;
      		0) break ;;
      		*) echo "Invalid" ;;
    	esac
  	done
}

# ==== DEPARTMENTS ====
add_department() {
	read -r -p "Enter department name (e.g.Choir, Ushering, Ministers, Media): " dept_name
	dept_name -$(echo "$dept_name")
	dept_esc=$(escape "$dept_name")
	if psql -U postgres -h localhost -d "$DB" -c "INSERT INTO departments (name) VALUES ('$dept_esc');"; then
		echo "Department added!"
	else
		echo "Failed to add department"
	fi
}

assign_to_department() {
	read -r -p "Enter member ID: " member_id
	echo "Available departments:"
	psql -U postgres -h localhost -d "$DB" -c "SELECT department_id, name FROM departments ORDER BY name;"
	read -r -p "Enter department ID: " dept_id
	if psql -U postgres -h localhost -d "$DB" -c "INSERT INTO member_department (member_id, department_id) VALUES ('$member_id', '$dept_id');"; then
		echo "Member Assigned!"
	else
		echo "Failed to assign member"
	fi
}
remove_from_department() {
	read -r -p "Enter member ID: " member_id
	read -r -p "Enter department ID to remove: " dept_id
	psql -U postgres -h localhost -d "$DB" -c "DELETE FROM member_department WHERE member_id = '$member_id' AND department_id = '$dept_id';"
	echo "Removed if it existed"
}
department_menu() {
	while true; do
		echo "=== Departments ==="
		echo "1. Add department"
		echo "2. List departments"
		echo "3. Assign member to department"
		echo "4. Remove member from department"
		echo "5. List members in a department"
		echo "6. List departments for a member"
		echo "0. Back"
		read -r -p "Choose: " choice
		case "$choice" in
			1) add_department ;;
			2) psql -U postgres -h localhost -d "$DB" -c "SELECT d.department_id, d.name, COUNT(md.member_id) AS member_count FROM departments d LEFT JOIN member_department md ON md.department_id = d.department_id GROUP BY d.department_id, d.name ORDER BY d.name;" ;;
			3) assign_to_department ; break ;;
			4) remove_from_department ;;
			5) read -r -p "Enter department ID: " dept_id; psql -U postgres -h localhost -d "$DB" -c "SELECT m.member_id, m.member_fullname FROM member_department md JOIN members m ON m.member_id = md.member_id WHERE md.department_id = '$dept_id' ORDER BY m.member_fullname;" ;;
			6) read -r -p "Enter member ID: " member_id; psql -U postgres -h localhost -d "$DB" -c "SELECT d.department_id, d.name FROM member_department md JOIN departments d ON d.department_id = md.department_id WHERE md.member_id = '$member_id' ORDER BY d.name;" ;;
			0) break ;;
			*) echo "Invalid" ;;
		esac
	done
}
while true; do
	echo "=====ChurchFlow Menu====="
	echo "1. Manage members"
	echo "2. Record attendance"
	echo "3. Record Tithes/Offerings"
	echo "4. Prayer requests"
	echo "5. Events"
	echo "6. Departments"
	echo "0. Exit"
	read -r -p "Choose: " choice
	case "$choice" in
		1) members_menu ;;
		2) attendance_menu ;;
		3) tithes_menu ;;
		4) prayer_menu ;;
		5) events_menu ;;
		6) department_menu ;;
		0) echo "Goodbye !"; exit 0 ;;
		*) echo "Invalid Option" ;;
	esac
done 

