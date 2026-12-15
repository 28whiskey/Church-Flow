CREATE TABLE IF NOT EXISTS members (
    member_id SERIAL PRIMARY KEY,
    member_fullname VARCHAR(100) NOT NULL,
    contact_info VARCHAR(40) UNIQUE,
    gender VARCHAR(40),
    status VARCHAR(20) DEFAULT 'Active',
    date_joined DATE DEFAULT CURRENT_DATE
);

CREATE TABLE IF NOT EXISTS departments (
    department_id SERIAL PRIMARY KEY,
    name VARCHAR(50) UNIQUE NOT NULL
);

CREATE TABLE IF NOT EXISTS member_department (
    member_id INT REFERENCES members (member_id) ON DELETE CASCADE,
    department_id INT REFERENCES departments (department_id) ON DELETE CASCADE,
    PRIMARY KEY (member_id, department_id)
);

CREATE TABLE IF NOT EXISTS attendance (
    attendance_id SERIAL PRIMARY KEY,
    member_id INT REFERENCES members (member_id) ON DELETE CASCADE,
    service_date DATE NOT NULL DEFAULT CURRENT_DATE,
    service_type VARCHAR(20) NOT NULL CHECK (
        service_type IN (
            'Sunday',
            'Wednesday',
            'Friday'
        )
    ),
    status VARCHAR(20) DEFAULT 'Present' CHECK (
        status IN ('Present', 'Late', 'Absent')
    ),
    UNIQUE (
        member_id,
        service_date,
        service_type
    )
);

CREATE TABLE IF NOT EXISTS tithes_offerings (
    id SERIAL PRIMARY KEY,
    member_id INT REFERENCES members (member_id) ON DELETE SET NULL,
    amount NUMERIC(12, 2) NOT NULL CHECK (amount > 0),
    currency VARCHAR(10) DEFAULT 'NGN',
    type VARCHAR(25) NOT NULL CHECK (
        type IN (
            'Tithe',
            'Offering',
            'Seed',
            'Welfare',
            'Thanskgiving'
        )
    ),
    payment_method VARCHAR(20) NOT NULL DEFAULT 'Cash' CHECK (
        payment_method IN (
            'Cash',
            'Bank Transfer',
            'Cheque'
        )
    ),
    payment_date DATE DEFAULT CURRENT_DATE,
    service_type VARCHAR(20) CHECK (
        service_type IN (
            'Sunday',
            'Wednesday',
            'Friday'
        )
    ),
    notes TEXT,
    recorded_by VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS prayer_requests (
    id SERIAL PRIMARY KEY,
    member_id INT REFERENCES members (member_id) ON DELETE SET NULL,
    request_text TEXT NOT NULL,
    category VARCHAR(40) NOT NULL CHECK (
        category IN (
            'Healing',
            'Finance',
            'Family',
            'Marriage',
            'Job',
            'Academic',
            'Salvation',
            'Other'
        )
    ),
    priority VARCHAR(15) DEFAULT 'Normal' CHECK (
        priority IN ('Normal', 'Urgent', 'Low')
    ),
    is_confidential BOOLEAN DEFAULT TRUE,
    is_anonymous BOOLEAN DEFAULT FALSE,
    status VARCHAR(20) DEFAULT 'Pending' CHECK (
        status IN (
            'Pending',
            'In Prayer',
            'Answered',
            'Closed'
        )
    ),
    assigned_to INT REFERENCES members (member_id) ON DELETE SET NULL,
    follow_up_date DATE,
    testimony TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS events (
    id SERIAL PRIMARY KEY,
    title VARCHAR(150) NOT NULL,
    description TEXT,
    event_type VARCHAR(30) NOT NULL CHECK (
        event_type IN (
            'Service',
            'Outreach',
            'Conference',
            'Meeting',
            'Wedding',
            'Burial',
            'Special Program',
            'Other'
        )
    ),
    event_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME,
    location VARCHAR(150) DEFAULT 'Church Auditorium',
    organizer_id INT REFERENCES members (member_id) ON DELETE SET NULL,
    status VARCHAR(30) DEFAULT 'Upcoming' CHECK (
        status IN (
            'Upcoming',
            'Ongoing',
            'Completed',
            'Cancelled'
        )
    ),
    budget NUMERIC(12, 2) DEFAULT 0 CHECK (budget >= 0),
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);