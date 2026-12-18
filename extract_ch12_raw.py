import fitz

pdf_path = r'F:\Web Apps\web test android app\pdf books\Anesthesiology_A_Comprehensive_Board_Review.pdf'
doc = fitz.open(pdf_path)

text = []
for i in range(347, 378):
    text.append(doc.load_page(i).get_text())

with open('ch12_raw.txt', 'w', encoding='utf-8') as f:
    f.write('\n'.join(text))
