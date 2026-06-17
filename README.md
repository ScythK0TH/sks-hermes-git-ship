## ขั้นตอนการทำแบบ Step-by-Step

### Step 1: สร้าง Dockerfile สำหรับ `hermes-git-ship`

สร้างโฟลเดอร์เปล่าๆ บน Host (เช่น `~/git-ship-build`) แล้วสร้างไฟล์ชื่อ `Dockerfile` เพื่อกำหนดสิทธิ์ให้ตรงกับ Container หลัก:

```dockerfile
FROM alpine:latest

# ติดตั้ง git และ openssh-client 
RUN apk add --no-cache git openssh-client

# สร้าง User ใหม่ชื่อ shipper และกำหนด UID ให้เป็น 10000 เท่ากับโฟลเดอร์ .hermes
RUN adduser -D -u 10000 shipper

USER shipper
WORKDIR /home/shipper

# สร้างโฟลเดอร์สำหรับเก็บ SSH Key ล่วงหน้าเพื่อ Lock สิทธิ์การเข้าถึง
RUN mkdir -p /home/shipper/.ssh && chmod 700 /home/shipper/.ssh

# สั่งให้ Container รันค้างไว้รอรับคำสั่ง Backup
CMD ["sleep", "infinity"]

```

### Step 2: Build และ Run Container

รันคำสั่งเหล่านี้บนเครื่อง Host เพื่อทำการ Build และสั่งเปิดใช้งาน Container:

```bash
# 1. Build Image 
docker build -t hermes-git-ship:latest .

# 2. รัน Container พร้อม Mount โฟลเดอร์ .hermes และสร้าง Named Volume สำหรับ SSH
docker run -d \
  --name hermes-git-ship \
  -v /path/to/.hermes:/home/shipper/hermes-data \
  -v hermes-ssh-secure:/home/shipper/.ssh \
  hermes-git-ship:latest

```

> ⚠️ **คำแนะนำ:** เปลี่ยน `/path/to/.hermes` ให้เป็น Path จริงที่อยู่บน Host ของคุณ

---

### Step 3: ตั้งค่า SSH Key และ Git (ทำครั้งแรกครั้งเดียว)

เราจะมุดเข้าไปใน Container `hermes-git-ship` เพื่อทำการสร้าง SSH Key และเชื่อมต่อกับ Git Repo ของคุณ

```bash
# 1. มุดเข้าไปใน Container
docker exec -it hermes-git-ship sh

# 2. สร้าง SSH Key ใหม่ภายใน Container (สิทธิ์จะเป็นของ UID 10000 ทันที)
ssh-keygen -t ed25519 -C "backup-shipper@hermes" -f /home/shipper/.ssh/id_ed25519 -N ""

# 3. ดู Public Key เพื่อเอาไปแปะใน GitHub/GitLab (Deploy Keys หรือ Settings)
cat /home/shipper/.ssh/id_ed25519.pub

```

*นำเอาข้อความที่ได้จากคำสั่ง `cat` ไปใส่ในระบบ Private Git Repo ของคุณให้เรียบร้อย*

ต่อมา ให้ทำการตั้งค่า Git ภายในโฟลเดอร์ข้อมูล:

```bash
# 4. ย้ายเข้าไปที่โฟลเดอร์ข้อมูลที่ Mount มา
cd /home/shipper/hermes-data

# 5. สั่งกำหนดความน่าเชื่อถือให้กับ Host ของ Git (เช่น github.com)
ssh-keyscan github.com >> /home/shipper/.ssh/known_hosts

# 6. เริ่มต้นใช้งาน Git และตั้งค่าเบื้องต้น
git init
git config --global user.name "Hermes Backup Bot"
git config --global user.email "bot@hermes.local"

# 7. ผูกกับ Private Repo ของคุณ
git remote add origin git@github.com:YOUR_USERNAME/YOUR_PRIVATE_REPO.git

```

---

## วิธีการใช้งาน (Usage) ในครั้งต่อๆ ไป

เมื่อคุณต้องการทำ Backup (หรือจะเอาไปตั้งใน Cron job ของ Host ก็ได้) คุณสามารถยิงคำสั่งเข้าไปทำงานจากภายนอกได้ทันที โดยไม่ต้องมุดเข้าไปใน Container อีกรอบ:

### สั่ง Backup แบบ Manual (จากเครื่อง Host)

รันคำสั่งชุดนี้บน Host `ubuntu` ของคุณได้เลย:

```bash
docker exec -it -w /home/shipper/hermes-data hermes-git-ship sh -c "
  git add . && \
  git commit -m 'Backup at \$(date +\"%Y-%m-%d %H:%M:%S\")' && \
  git push origin main
"

```

### การประยุกต์ใช้เพื่อความอัตโนมัติ (Automation)

หากต้องการให้มัน Backup ตัวเองทุกๆ เที่ยงคืน คุณเพียงแค่สร้างไฟล์สคริปต์สั้นๆ ไว้บน Host หรือผูกสคริปต์นี้ไว้กับ `crontab -e` ของเครื่องหลัก:

```bash
0 0 * * * docker exec -w /home/shipper/hermes-data hermes-git-ship sh -c "git add . && git commit -m 'Auto-backup' && git push origin main" > /dev/null 2>&1

```

---

## วิธีการตั้งค่าใหม่ (ปรับจาก Step 3 เดิม)

ให้มุดเข้าไปใน Container `hermes-git-ship` แล้วรันชุดคำสั่งนี้แทนครับ:

### 1. สร้าง Git ไว้ข้างนอกโฟลเดอร์ข้อมูล

เราจะสร้างโฟลเดอร์เก็บระบบ Git ไว้ที่ `/home/shipper/hermes.git` (ซึ่งจะอยู่ใน Container/Volume ไม่เกี่ยวกับ Host)

```bash
# มุดเข้า container
docker exec -it hermes-git-ship sh

# สร้างโฟลเดอร์สำหรับ Git แยกต่างหาก
mkdir -p /home/shipper/hermes.git
cd /home/shipper/hermes.git

# สั่ง Git Init ที่นี่
git init

# ตั้งค่าบอก Git ว่า "ให้ไปส่องและดึงไฟล์มาจากโฟลเดอร์ .hermes นะ"
git config core.worktree /home/shipper/hermes-data

```

### 2. ใส่กฎการกรองไฟล์ (แทนการใช้ .gitignore)

ในทุกๆ Git Repo จะมีไฟล์ลับไฟล์หนึ่งชื่อว่า `.git/info/exclude` มันทำหน้าที่เหมือน `.gitignore` ทุกประการ แต่**จะซ่อนตัวอยู่เงียบๆ ในระบบของ Git เท่านั้น** ไม่โผล่ออกมาข้างนอก

ให้คุณเอาสคริปต์กรองไฟล์ (จากคำตอบก่อนหน้านี้) ไปเขียนลงในไฟล์นี้แทน โดยใช้คำสั่ง:

```bash
vi /home/shipper/hermes.git/.git/info/exclude

```

*(กด `i` เพื่อพิมพ์ แปะโค้ดตัวกรองลงไป เสร็จแล้วกด `Esc` พิมพ์ `:wq` แล้วกด `Enter` เพื่อเซฟ)*

### 3. ตั้งค่า Remote และจูนระบบให้พร้อม

```bash
# ผูกกับ Private Repo ของคุณ
git remote add origin git@github.com:YOUR_USERNAME/YOUR_PRIVATE_REPO.git

# สั่งให้ Git จำหลักแหล่งให้ถูกต้อง
git config --global user.name "Hermes Backup Bot"
git config --global user.email "bot@hermes.local"

```

---

## วิธีใช้งานตอนสั่ง Backup (ปรับคำสั่งเล็กน้อย)

เวลาคุณจะสั่ง Backup จากเครื่อง Host เนื่องจากตัว Git Repo มันย้ายบ้านไปอยู่ที่ `/home/shipper/hermes.git` แล้ว เวลาสั่งงานเราแค่ต้องบอก Path มันให้ถูกครับ:

```bash
docker exec -it -w /home/shipper/hermes.git hermes-git-ship sh -c "
  git add . && \
  git commit -m 'Backup at \$(date +\"%Y-%m-%d %H:%M:%S\")' && \
  git push origin main
"

```