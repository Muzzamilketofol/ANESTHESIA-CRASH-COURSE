import fitz
pdf_path = r'F:\Web Apps\web test android app\pdf books\Anesthesiology_A_Comprehensive_Board_Review.pdf'
doc = fitz.open(pdf_path)

for page_num in range(375, 379):
    page = doc.load_page(page_num)
    print(f'--- PAGE {page_num+1} ---')
    print(page.get_text()[:200])
