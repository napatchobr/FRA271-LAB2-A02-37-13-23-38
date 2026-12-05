BLDC Lab 2.3 - ชุด A (แบ่งจากข้อมูลชุดเดียวกันเป็น 2 ชุด ไม่ซ้ำกัน) (ถ่ายวันที่ 23 พ.ย. 2026 เวลา 17:48-18:28)

โครงสร้างโฟลเดอร์
-----------------
0_ForReport/        รูปที่คัดไว้พร้อมแปะลงเล่ม (ระดับละ 3 รูป)
                    Fig<n>a_..._MotorPilot.png  หน้าจอ Motor Pilot (crop เฉพาะส่วนที่ใช้)
                    Fig<n>b_..._Waveform.png    BEMF 3 เฟส เต็มหลายคาบ (1-2 ms/div)
                    Fig<n>c_..._Zoom.png        ซูมดู trapezoid / ช่วง floating / PWM (100-200 us/div)
                    Fig7_PWM_70kHz_5us.png      ซูม PWM 70 kHz (คาบ 14.28 us)
1_Fwd_1542rpm/ ... 6_Rev_6012rpm/
                    แยกตามความเร็วที่ตั้ง (Fwd = หมุนทิศบวก, Rev = Speed Ref ติดลบ)
    MotorPilot/       หน้าจอคอม Motor Pilot  ชื่อไฟล์ลงท้ายด้วย Mechanical Speed ที่อ่านได้
    Scope_Waveform/   oscilloscope 500 us - 2 ms/div (เห็นหลายคาบ ใช้หาความถี่)
    Scope_Zoom/       oscilloscope 100 - 200 us/div (รูปทรง trapezoid, PWM chopping)
    Scope_PWM/        oscilloscope 5 - 50 us/div (ดูสัญญาณ PWM)
    ทุกโฟลเดอร์ย่อยเรียงเลข 01, 02, ... ตามเวลาที่ถ่าย

index.csv           ทุกไฟล์: ชื่อใหม่, เวลาที่ถ่าย, Speed Ref, ความเร็วจาก Motor Pilot,
                    time/div, ความถี่ไฟฟ้าโดยประมาณ, ชื่อไฟล์เดิม
summary_speed.csv   ค่าเฉลี่ยต่อระดับ: Motor Pilot เทียบ rpm ที่คำนวณจาก rpm = 60 f / 7

หมายเหตุ
--------
- ความถี่ใน index.csv วัดจากพิกเซลในภาพ (จอ 14 ช่อง x 50 px) คลาดเคลื่อนได้ ~1-2%
- ห้ามใช้ค่า 1/dX ที่แสดงบนจอ oscilloscope: cursor ส่วนใหญ่ไม่ได้คร่อม 1 คาบไฟฟ้า
- Rev1542_Waveform_14_500us (285 Hz) เป็นช่วงที่ความเร็วกำลังเปลี่ยน ไม่นำไปคิดค่าเฉลี่ย
- มอเตอร์ A2212 13T: 14 ขั้ว = 7 pole pairs, 6-Step sensorless, PWM 70 kHz, Vbus 12 V
