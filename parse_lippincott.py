import PyPDF2

pdf_path = r"F:\Web Apps\web test android app\pdf books\Lippincott s Anesthesia Review_ 1001 Questions and Answers (2015).pdf fil-1.pdf"

def extract_text():
    with open(pdf_path, 'rb') as file:
        reader = PyPDF2.PdfReader(file)
        
        text = ""
        for i in range(30, 50):
            if i < len(reader.pages):
                page = reader.pages[i]
                text += f"--- PAGE {i} ---\n"
                text += page.extract_text() + "\n"
            
        with open('lippincott_sample2.txt', 'w', encoding='utf-8') as out_file:
            out_file.write(text)
        print("Sample text saved to lippincott_sample2.txt")

if __name__ == '__main__':
    extract_text()
