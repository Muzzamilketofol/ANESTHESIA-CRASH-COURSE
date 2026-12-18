import re
import json

with open('ch12_raw.txt', 'r', encoding='utf-8') as f:
    text = f.read()

# Try to find split point
split_marker = 'CHAPTER 12 ANSWERS'
if split_marker not in text:
    split_marker = 'ANSWERS'

parts = text.split(split_marker)
questions_part = parts[0]
answers_part = parts[1] if len(parts) > 1 else ''

def clean_page_headers(t):
    t = re.sub(r'\n\s*\d+\s*.\s*ANESTHESIOLOGY.*?\n', '\n', t)
    t = re.sub(r'\n\s*12\.\s*NEUROANESTHESIA.*?\n', '\n', t)
    return t

questions_part = clean_page_headers(questions_part)
answers_part = clean_page_headers(answers_part)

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

# Find questions. Look for "\n 1. ", "\n 2. ", etc. 
# We need to make sure we don't match things inside options.
question_blocks = list(re.finditer(r'(?:^|\n)\s*(\d+)\.\s+(.*?)(?=(?:^|\n)\s*\d+\.\s+(?!\s*ANSWER)|\Z)', questions_part, re.DOTALL))

parsed_questions = []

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
    
    parsed_questions.append({
        'question': q_text,
        'options': options,
        'correctAnswer': ans_info['correctAnswer'],
        'explanation': ans_info['explanation'],
        'chapterSource': '12',
        'masterQuestionNumber': q_num
    })

with open('ch12_parsed.json', 'w', encoding='utf-8') as f:
    json.dump(parsed_questions, f, indent=2)

print(f"Parsed {len(parsed_questions)} questions.")
print(f"Found {len(answers)} answers.")
