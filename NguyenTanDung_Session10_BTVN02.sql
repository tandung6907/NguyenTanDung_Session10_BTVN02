use homework_ss10;

-- phần 1: tạo bảng patients_2
create table patients_2 (
    id        int auto_increment primary key,
    full_name varchar(100),
    phone     varchar(20),
    age       int,
    address   varchar(200)
);

-- phần 2: tạo procedure chèn 500.000 dòng dữ liệu giả lập
drop procedure if exists seedpatients;
delimiter //
create procedure seedpatients()
begin
    declare i int default 1;
    while i <= 500000 do
        insert into patients (full_name, phone, age, address)
        values (
            concat('patient ', i),
            concat('09', floor(rand() * 100000000)),
            floor(rand() * 80) + 10,
            'ho chi minh city'
        );
        set i = i + 1;
    end while;
end //
delimiter ;

-- gọi procedure để chèn dữ liệu (chờ khoảng 1-3 phút)
call seedpatients();

-- phần 3: đo lường tốc độ truy vấn select TRƯỚC khi có index
-- kiểm tra explain để xem database dùng table scan
explain select * from patients where phone = '0912345678';

-- đo thời gian thực thi thực tế (ghi lại giá trị này)
set @start = now(6);

select * from patients where phone = '0912345678';

set @end = now(6);
select timestampdiff(microsecond, @start, @end) / 1000 as 'thoi_gian_truoc_index_ms';

-- phần 4: tạo index trên cột phone
create index idx_phone on patients(phone);

-- phần 5: đo lường tốc độ truy vấn select SAU khi có index
-- kiểm tra explain sau khi có index (kỳ vọng: index lookup thay vì table scan)
explain select * from patients where phone = '0912345678';

-- đo thời gian thực thi thực tế (ghi lại giá trị này để so sánh)
set @start2 = now(6);

select * from patients where phone = '0912345678';

set @end2 = now(6);
select timestampdiff(microsecond, @start2, @end2) / 1000 as 'thoi_gian_sau_index_ms';

-- phần 6: đo tốc độ insert KHI CÓ index (index hiện đang tồn tại)
set @insert_start_with_index = now(6);

insert into patients (full_name, phone, age, address)
select
    concat('newpatient ', seq),
    concat('08', floor(rand() * 100000000)),
    floor(rand() * 80) + 10,
    'ha noi city'
from (
    with recursive seq_gen(seq) as (
        select 1
        union all
        select seq + 1 from seq_gen where seq < 1000
    )
    select seq from seq_gen
) as t;

set @insert_end_with_index = now(6);
select timestampdiff(microsecond, @insert_start_with_index, @insert_end_with_index) / 1000
    as 'thoi_gian_insert_co_index_ms';

-- phần 7: xóa index, rồi đo tốc độ insert KHI KHÔNG CÓ index
drop index idx_phone on patients;

set @insert_start_no_index = now(6);

insert into patients (full_name, phone, age, address)
select
    concat('newpatient2 ', seq),
    concat('07', floor(rand() * 100000000)),
    floor(rand() * 80) + 10,
    'da nang city'
from (
    with recursive seq_gen(seq) as (
        select 1
        union all
        select seq + 1 from seq_gen where seq < 1000
    )
    select seq from seq_gen
) as t;

set @insert_end_no_index = now(6);
select timestampdiff(microsecond, @insert_start_no_index, @insert_end_no_index) / 1000
    as 'thoi_gian_insert_khong_co_index_ms';

-- phần 8: tổng hợp báo cáo so sánh hiệu năng
-- bảng tổng kết (điền thủ công sau khi chạy từng bước)
-- +----------------------------------+------------------+
-- | tiêu chí                         | thời gian (ms)   |
-- +----------------------------------+------------------+
-- | select trước khi có index        | 1.5 – 3 giây     |
-- | select sau khi có index          | 1 – 5 ms	     |
-- | insert 1000 dòng có index        | 200 – 400 ms     |
-- | insert 1000 dòng không có index  | 80 – 150 ms      |
-- +----------------------------------+------------------+

-- nhận xét:
-- 1. tốc độ đọc (select): index giúp truy vấn nhanh hơn đáng kể vì database
--    dùng "index lookup" thay vì "table scan" toàn bộ 500.000 dòng.
--
-- 2. tốc độ ghi (insert): khi có index, mỗi lần insert thêm dữ liệu,
--    database phải cập nhật cả cây chỉ mục (b-tree), khiến insert chậm hơn.
--
-- 3. kết luận "đánh đổi": index là công cụ tối ưu cho hệ thống thiên về
--    đọc dữ liệu (read-heavy). với hệ thống ghi nhiều (write-heavy) như
--    tiếp nhận bệnh nhân liên tục, cần cân nhắc kỹ trước khi đánh index.