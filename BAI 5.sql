
/*

1. FLOWCHART LUỒNG XỬ LÝ

[START]
   |
   v
[Receive Input]
(patient_id, doctor_id, admit_time, department_id)
   |
   v
[START TRANSACTION]
   |
   v
[Check Department Exists ?]
   |
   |---- NO ----> [ROLLBACK] RETURN:"Rejected: Department does not exist"
   |              
   |               
   |
   v
[Check Patient Staying ?]
   |
   |---- YES ---> [ROLLBACK]RETURN:"Rejected: Patient already admitted"
   |               
   |               
   |
   v
[CALL FindAvailableBed()]
   |
   v
[Receive bed_id]
   |
   |---- NULL ---> [ROLLBACK]RETURN:"Rejected: No available beds"
   |                
   |                
   |
   v
[Create Appointment]
   |
   v
[Assign Bed]
   |
   v
[Update Bed Status = OCCUPIED]
   |
   v
[COMMIT]
   |
   v
"Admission completed successfully"
   |
   v
[END]
Procedure Master:
spEmergencyAdmission()

Procedure Child:
spFindAvailableBed()

Cách truyền dữ liệu:
Procedure Master gọi Procedure Child
Procedure Child trả về mã giường thông qua OUT parameter

Ví dụ:
CALL spFindAvailableBed(p_department_id, v_bed_id);

=> OUT parameter phù hợp nhất
vì:
Procedure phụ chỉ cần trả dữ liệu ngược lại
Không cần cập nhật giá trị đầu vào

*/

CREATE DATABASE IF NOT EXISTS emergency_admission_db;

USE emergency_admission_db;

CREATE TABLE Departments (
    department_id INT PRIMARY KEY AUTO_INCREMENT,
    department_name VARCHAR(100)
);

CREATE TABLE Doctors (
    doctor_id INT PRIMARY KEY AUTO_INCREMENT,
    doctor_name VARCHAR(100)
);

CREATE TABLE Patients (
    patient_id INT PRIMARY KEY AUTO_INCREMENT,
    patient_name VARCHAR(100)
);

CREATE TABLE Beds (
    bed_id INT PRIMARY KEY AUTO_INCREMENT,
    department_id INT,
    bed_status VARCHAR(20),
    FOREIGN KEY (department_id)
        REFERENCES Departments(department_id)
);

CREATE TABLE Appointments (
    appointment_id INT PRIMARY KEY AUTO_INCREMENT,
    patient_id INT,
    doctor_id INT,
    admit_time DATETIME,
    department_id INT,
    FOREIGN KEY (patient_id)
        REFERENCES Patients(patient_id),
    FOREIGN KEY (doctor_id)
        REFERENCES Doctors(doctor_id),
    FOREIGN KEY (department_id)
        REFERENCES Departments(department_id)
);

CREATE TABLE Admissions (
    admission_id INT PRIMARY KEY AUTO_INCREMENT,
    patient_id INT,
    bed_id INT,
    admission_status VARCHAR(20),
    FOREIGN KEY (patient_id)
        REFERENCES Patients(patient_id),
    FOREIGN KEY (bed_id)
        REFERENCES Beds(bed_id)
);


INSERT INTO Departments(department_name)
VALUES
('Emergency'),
('Cardiology');

INSERT INTO Doctors(doctor_name)
VALUES
('Dr. Smith'),
('Dr. Brown');

INSERT INTO Patients(patient_name)
VALUES
('Nguyen Van A'),
('Tran Thi B'),
('Le Van C');

INSERT INTO Beds(department_id, bed_status)
VALUES
(1, 'AVAILABLE'),
(1, 'AVAILABLE'),
(2, 'OCCUPIED');

DELIMITER //

CREATE PROCEDURE spFindAvailableBed(
    IN p_department_id INT,
    OUT p_bed_id INT
)
BEGIN

    SELECT bed_id
    INTO p_bed_id
    FROM Beds
    WHERE department_id = p_department_id
      AND bed_status = 'AVAILABLE'
    LIMIT 1;

END //

DELIMITER ;

DELIMITER //

CREATE PROCEDURE spEmergencyAdmission(
    IN p_patient_id INT,
    IN p_doctor_id INT,
    IN p_admit_time DATETIME,
    IN p_department_id INT,
    OUT p_message VARCHAR(255)
)
BEGIN

    DECLARE v_bed_id INT;
    DECLARE v_department_count INT;
    DECLARE v_patient_staying INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'System Error - Transaction Rolled Back';
    END;

    START TRANSACTION;

    SELECT COUNT(*)
    INTO v_department_count
    FROM Departments
    WHERE department_id = p_department_id;

    IF v_department_count = 0 THEN

        ROLLBACK;

        SET p_message =
        'Rejected: Department does not exist';

    ELSE

        SELECT COUNT(*)
        INTO v_patient_staying
        FROM Admissions
        WHERE patient_id = p_patient_id
          AND admission_status = 'ACTIVE';

        IF v_patient_staying > 0 THEN

            ROLLBACK;

            SET p_message =
            'Rejected: Patient already admitted';

        ELSE

            CALL spFindAvailableBed(
                p_department_id,
                v_bed_id
            );

            IF v_bed_id IS NULL THEN

                ROLLBACK;

                SET p_message =
                'Rejected: No available beds';

            ELSE

                INSERT INTO Appointments(
                    patient_id,
                    doctor_id,
                    admit_time,
                    department_id
                )
                VALUES(
                    p_patient_id,
                    p_doctor_id,
                    p_admit_time,
                    p_department_id
                );

                INSERT INTO Admissions(
                    patient_id,
                    bed_id,
                    admission_status
                )
                VALUES(
                    p_patient_id,
                    v_bed_id,
                    'ACTIVE'
                );

                UPDATE Beds
                SET bed_status = 'OCCUPIED'
                WHERE bed_id = v_bed_id;

                COMMIT;

                SET p_message =
                'Admission completed successfully';

            END IF;

        END IF;

    END IF;

END //

DELIMITER ;

CALL spEmergencyAdmission(
    1,
    1,
    NOW(),
    1,
    @msg
);

SELECT @msg;

SELECT * FROM Admissions;
SELECT * FROM Beds;

CALL spEmergencyAdmission(
    2,
    1,
    NOW(),
    2,
    @msg
);

SELECT @msg;

CALL spEmergencyAdmission(
    1,
    1,
    NOW(),
    1,
    @msg
);

SELECT @msg;

CALL spEmergencyAdmission(
    3,
    1,
    NOW(),
    999,
    @msg
);

SELECT @msg;

SELECT * FROM Departments;

SELECT * FROM Beds;

SELECT * FROM Appointments;

SELECT * FROM Admissions;

/*
SYSTEM FEATURES:
Transaction Control
COMMIT / ROLLBACK
Master Procedure
Child Procedure
OUT Parameter Communication
Error Handling
Clean Code Naming Convention

BUSINESS GUARANTEE:
No appointment without bed
No duplicate active admission
Automatic rollback on failure
Centralized admission automation
*/