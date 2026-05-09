DELIMITER //

-- Trigger 1: Xử lý khi thêm lịch mới (INSERT)
CREATE TRIGGER PreventDoubleBooking_Insert
BEFORE INSERT ON Appointments
FOR EACH ROW
BEGIN
    DECLARE booking_count INT;

    -- Kiểm tra xem bác sĩ đã có lịch nào chưa bị hủy vào khung giờ này chưa
    SELECT COUNT(*) INTO booking_count
    FROM Appointments
    WHERE doctor_id = NEW.doctor_id 
      AND appointment_date = NEW.appointment_date
      AND status != 'Cancelled'; -- Giải quyết Ngoại lệ 1

    IF booking_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
    END IF;
END //

-- Trigger 2: Xử lý khi cập nhật/dời lịch (UPDATE)
CREATE TRIGGER PreventDoubleBooking_Update
BEFORE UPDATE ON Appointments
FOR EACH ROW
BEGIN
    DECLARE booking_count INT;

    -- Chỉ kiểm tra trùng lịch nếu bác sĩ hoặc giờ khám bị thay đổi
    -- Hoặc nếu trạng thái chuyển từ Cancelled sang một trạng thái khác
    SELECT COUNT(*) INTO booking_count
    FROM Appointments
    WHERE doctor_id = NEW.doctor_id 
      AND appointment_date = NEW.appointment_date
      AND status != 'Cancelled'   -- Giải quyết Ngoại lệ 1
      AND appointment_id != NEW.appointment_id; -- Giải quyết Ngoại lệ 2 (Quan trọng nhất)

    IF booking_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
    END IF;
END //

DELIMITER ;

-- 1. Lịch mới đưa vào khung giờ hoàn toàn trống (Giả sử 08:00 chưa có ai)
INSERT INTO Appointments (doctor_id, appointment_date, status) 
VALUES (10, '2026-06-01 08:00:00', 'Pending');
-- Kết quả: Thành công.

-- 2. Lịch mới đưa vào khung giờ đang có ca 'Pending' (Trùng với khung giờ 08:00 vừa tạo)
INSERT INTO Appointments (doctor_id, appointment_date, status) 
VALUES (10, '2026-06-01 08:00:00', 'Pending');
-- Kết quả: Bị chặn & Báo lỗi: "Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này".

-- 3. Lịch mới đưa vào khung giờ đang có ca 'Cancelled'
-- Bước a: Hủy ca lúc 08:00
UPDATE Appointments SET status = 'Cancelled' WHERE doctor_id = 10 AND appointment_date = '2026-06-01 08:00:00';
-- Bước b: Thêm lịch mới vào chính giờ đó
INSERT INTO Appointments (doctor_id, appointment_date, status) 
VALUES (10, '2026-06-01 08:00:00', 'Pending');
-- Kết quả: Thành công (Vượt qua Ngoại lệ 1).

-- 4. Cập nhật trạng thái một ca khám từ 'Pending' sang 'Completed'
-- Giả sử ca vừa tạo có appointment_id = 500
UPDATE Appointments 
SET status = 'Completed' 
WHERE appointment_id = 500;
-- Kết quả: Thành công (Vượt qua Ngoại lệ 2 - Không bị trùng với chính mình).