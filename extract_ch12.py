import fitz
import json

pdf_path = r'F:\Web Apps\web test android app\pdf books\Anesthesiology_A_Comprehensive_Board_Review.pdf'
doc = fitz.open(pdf_path)

text = ""
for page_num in range(347, 350): # 0-indexed page numbers, toc says page 348
    page = doc.load_page(page_num)
    text += page.get_text()

with open('ch12_sample.txt', 'w', encoding='utf-8') as f:
    f.write(text)
