import fitz

pdf_path = r'F:\Web Apps\web test android app\pdf books\Anesthesiology_A_Comprehensive_Board_Review.pdf'
doc = fitz.open(pdf_path)
toc = doc.get_toc()

print('Table of Contents:')
for t in toc:
    print(t)
