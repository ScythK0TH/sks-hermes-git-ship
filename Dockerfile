FROM alpine:latest

# ติดตั้ง git และ openssh-client 
RUN apk add --no-cache git openssh-client tzdata
ENV TZ=Asia/Bangkok

# สร้าง User ใหม่ชื่อ shipper และกำหนด UID ให้เป็น 10000 เท่ากับโฟลเดอร์ .hermes
RUN adduser -D -u 10000 shipper

USER shipper
WORKDIR /home/shipper

# สร้างโฟลเดอร์สำหรับเก็บ SSH Key ล่วงหน้าเพื่อ Lock สิทธิ์การเข้าถึง
RUN mkdir -p /home/shipper/.ssh && chmod 700 /home/shipper/.ssh

# สั่งให้ Container รันค้างไว้รอรับคำสั่ง Backup
CMD ["sleep", "infinity"]