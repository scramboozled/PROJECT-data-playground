-- Drop table if it exists to start fresh
DROP TABLE IF EXISTS public.students;


-- Create the table
CREATE TABLE public.students (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50),
    email VARCHAR(100),
    major VARCHAR(50),
    gpa NUMERIC(3,2),
    enrollment_date DATE DEFAULT CURRENT_DATE
);

-- Insert 10 sample records
INSERT INTO public.students (name, email, major, gpa, enrollment_date) VALUES
('Alice Johnson', 'alice.j@example.com', 'Computer Science', 3.85, '2023-09-01'),
('Bob Smith', 'bob.s@example.com', 'Mathematics', 3.42, '2023-09-01'),
('Charlie Davis', 'charlie.d@example.com', 'Physics', 3.91, '2023-10-15'),
('Diana Prince', 'diana.p@example.com', 'History', 3.75, '2024-01-10'),
('Ethan Hunt', 'ethan.h@example.com', 'Engineering', 3.20, '2024-01-12'),
('Fiona Gallagher', 'fiona.g@example.com', 'Biology', 3.68, '2023-09-05'),
('George Miller', 'george.m@example.com', 'Economics', 3.50, '2023-11-20'),
('Hannah Abbott', 'hannah.a@example.com', 'Chemistry', 3.88, '2024-02-01'),
('Ian Wright', 'ian.w@example.com', 'Computer Science', 3.15, '2023-08-25'),
('Jenny Slate', 'jenny.s@example.com', 'Art History', 3.95, '2024-03-15');
