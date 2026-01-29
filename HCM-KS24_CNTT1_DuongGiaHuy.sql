DROP DATABASE IF EXISTS StudentManagement;
CREATE DATABASE StudentManagement;
USE StudentManagement;

CREATE TABLE Students (
    StudentID CHAR(5) PRIMARY KEY,
    FullName VARCHAR(50) NOT NULL,
    TotalDebt DECIMAL(10,2) DEFAULT 0
);

CREATE TABLE Subjects (
    SubjectID CHAR(5) PRIMARY KEY,
    SubjectName VARCHAR(50) NOT NULL,
    Credits INT CHECK (Credits > 0)
);

CREATE TABLE Grades (
    StudentID CHAR(5),
    SubjectID CHAR(5),
    Score DECIMAL(4,2) CHECK (Score BETWEEN 0 AND 10),
    PRIMARY KEY (StudentID, SubjectID),
    FOREIGN KEY (StudentID) REFERENCES Students(StudentID),
    FOREIGN KEY (SubjectID) REFERENCES Subjects(SubjectID)
);

CREATE TABLE GradeLog (
    LogID INT PRIMARY KEY AUTO_INCREMENT,
    StudentID CHAR(5),
    OldScore DECIMAL(4,2),
    NewScore DECIMAL(4,2),
    ChangeDate DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO Students (StudentID, FullName, TotalDebt) VALUES 
('SV01', 'Nguyen Van A', 3000000);

INSERT INTO Subjects (SubjectID, SubjectName, Credits) VALUES
('SUB01', 'Database', 3),
('SUB02', 'Java Core', 4);

DELIMITER //

CREATE TRIGGER tg_CheckScore
BEFORE INSERT ON Grades
FOR EACH ROW
BEGIN
    IF NEW.Score < 0 THEN
        SET NEW.Score = 0;
    ELSEIF NEW.Score > 10 THEN
        SET NEW.Score = 10;
    END IF;
END //

CREATE TRIGGER tg_LogGradeUpdate
AFTER UPDATE ON Grades
FOR EACH ROW
BEGIN
    INSERT INTO GradeLog (StudentID, OldScore, NewScore, ChangeDate)
    VALUES (OLD.StudentID, OLD.Score, NEW.Score, NOW());
END //

CREATE TRIGGER tg_PreventPassUpdate
BEFORE UPDATE ON Grades
FOR EACH ROW
BEGIN
    IF OLD.Score >= 4.0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Không được phép sửa điểm của sinh viên đã qua môn (>= 4.0).';
    END IF;
END //

CREATE PROCEDURE sp_PayTuition()
BEGIN
    DECLARE v_CurrentDebt DECIMAL(10,2);
    START TRANSACTION;
        UPDATE Students 
        SET TotalDebt = TotalDebt - 2000000 
        WHERE StudentID = 'SV01';
        
        SELECT TotalDebt INTO v_CurrentDebt 
        FROM Students 
        WHERE StudentID = 'SV01';
        
        IF v_CurrentDebt < 0 THEN
            ROLLBACK;
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Giao dịch thất bại: Số dư nợ không đủ.';
        ELSE
            COMMIT;
        END IF;
END //

CREATE PROCEDURE sp_DeleteStudentGrade(
    IN p_StudentID CHAR(5),
    IN p_SubjectID CHAR(5)
)
BEGIN
    DECLARE v_OldScore DECIMAL(4,2);
    START TRANSACTION;
        SELECT Score INTO v_OldScore 
        FROM Grades 
        WHERE StudentID = p_StudentID AND SubjectID = p_SubjectID;
        
        INSERT INTO GradeLog (StudentID, OldScore, NewScore, ChangeDate)
        VALUES (p_StudentID, v_OldScore, NULL, NOW());
        
        DELETE FROM Grades 
        WHERE StudentID = p_StudentID AND SubjectID = p_SubjectID;
        
        IF ROW_COUNT() = 0 THEN
            ROLLBACK;
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Không tìm thấy dữ liệu để xóa.';
        ELSE
            COMMIT;
        END IF;
END //

DELIMITER ;

INSERT INTO Grades(StudentID, SubjectID, Score) VALUES ('SV01', 'SUB01', 15);
SELECT * FROM Grades WHERE StudentID = 'SV01';

START TRANSACTION;
    INSERT INTO Students (StudentID, FullName) VALUES ('SV02', 'Ha Bich Ngoc');
    UPDATE Students SET TotalDebt = 5000000 WHERE StudentID = 'SV02';
COMMIT;
SELECT * FROM Students;

CALL sp_PayTuition();
SELECT * FROM Students WHERE StudentID = 'SV01';

INSERT INTO Grades(StudentID, SubjectID, Score) VALUES ('SV02', 'SUB02', 2.0);
CALL sp_DeleteStudentGrade('SV02', 'SUB02');
SELECT * FROM GradeLog;

UPDATE Grades SET Score = 8 WHERE StudentID = 'SV01' AND SubjectID = 'SUB01';