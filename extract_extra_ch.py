import fitz
import re
import json

pdf_path = r'F:\Web Apps\web test android app\pdf books\Anesthesiology_A_Comprehensive_Board_Review.pdf'
doc = fitz.open(pdf_path)

chapters = {
    '18': (580, 595),
    '19': (595, 606),
    '20': (606, 626),
    '21': (626, 640)
}

def clean_page_headers(t, chap_num):
    t = re.sub(r'\n\s*\d+\s*.\s*ANESTHESIOLOGY.*?\n', '\n', t)
    # The header format is e.g. "18. STATISTICS AND ETHICS"
    t = re.sub(r'\n\s*' + str(chap_num) + r'\.\s*[A-Z\s\-]+.*?\n', '\n', t)
    return t

all_parsed = []

for chap_num, (start_idx, end_idx) in chapters.items():
    text = []
    for i in range(start_idx, end_idx):
        text.append(doc.load_page(i).get_text())
    full_text = '\n'.join(text)
    
    split_marker = f'CHAPTER {chap_num} ANSWERS'
    if split_marker not in full_text:
        split_marker = 'ANSWERS'
    
    parts = full_text.split(split_marker)
    questions_part = parts[0]
    answers_part = parts[1] if len(parts) > 1 else ''
    
    questions_part = clean_page_headers(questions_part, chap_num)
    answers_part = clean_page_headers(answers_part, chap_num)
    
    answer_matches = list(re.finditer(r'(?:^|\n)\s*(\d+)\.\s*ANSWER:\s*([A-E])(.*?)(?=(?:^|\n)\s*\d+\.\s*ANSWER:|\Z)', answers_part, re.DOTALL))
    answers = {}
    for m in answer_matches:
        q_num = m.group(1).strip()
        correct = m.group(2).strip()
        expl = m.group(3).strip().replace('\n', ' ')
        expl = re.sub(r'\s+', ' ', expl)
        answers[q_num] = {
            'correctAnswer': correct,
            'explanation': expl
        }
    
    question_blocks = list(re.finditer(r'(?:^|\n)\s*(\d+)\.\s+(.*?)(?=(?:^|\n)\s*\d+\.\s+(?!\s*ANSWER)|\Z)', questions_part, re.DOTALL))
    
    for m in question_blocks:
        q_num = m.group(1).strip()
        q_content = m.group(2)
        
        opt_matches = list(re.finditer(r'(?:^|\n)\s*([A-E])\.\s+(.*?)(?=(?:^|\n)\s*[A-E]\.\s+|\Z)', q_content, re.DOTALL))
        
        if not opt_matches:
            continue
            
        q_text = q_content[:opt_matches[0].start()].strip().replace('\n', ' ')
        q_text = re.sub(r'\s+', ' ', q_text)
        
        options = []
        for om in opt_matches:
            opt_letter = om.group(1).strip()
            opt_text = om.group(2).strip().replace('\n', ' ')
            opt_text = re.sub(r'\s+', ' ', opt_text)
            options.append(f"{opt_letter}. {opt_text}")
            
        ans_info = answers.get(q_num, {'correctAnswer': 'A', 'explanation': ''})
        
        all_parsed.append({
            'question': q_text,
            'options': options,
            'correctAnswer': ans_info['correctAnswer'],
            'explanation': ans_info['explanation'],
            'chapterSource': chap_num,
            'masterQuestionNumber': q_num
        })
    print(f"Chapter {chap_num}: Parsed {len(question_blocks)} potential questions, {len(answer_matches)} answers")

with open('ch18_21_parsed.json', 'w', encoding='utf-8') as f:
    json.dump(all_parsed, f, indent=2)

print(f"Total parsed: {len(all_parsed)}")
