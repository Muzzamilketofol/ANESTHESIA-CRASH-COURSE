import re
import json

text = open('mcgraw_full.txt', 'r', encoding='utf-8').read()

chapters = [
    "Physics, Chemistry, and Mathematics",
    "Anesthesia Equipment",
    "Circulation",
    "Respiration",
    "Nervous System",
    "Renal, Hepatic, Endocrine, Hematologic, and Metabolic Systems",
    "Pharmacology",
    "General Anesthesia",
    "Regional Anesthesia",
    "Practice Test 1",
    "Pharmacology 2",
    "Regional Anesthesia 2",
    "Anesthesia for Cardiothoracic and Vascular Surgery",
    "Anesthesia for Neurosurgery",
    "Obstetric Anesthesia",
    "Pediatric Anesthesia",
    "Anesthesia for Miscellaneous Procedures",
    "Critical Care Medicine",
    "Acute and Chronic Pain",
    "Practice Test 2"
]

def parse_book(text):
    results = []
    
    chapter_splits = re.split(r'\nAnswers and Explanations\s*\n', text)
    
    print(f"Found {len(chapter_splits)} chapter splits (expected 21).")
    
    for i in range(1, 21):
        if i >= len(chapter_splits):
            break
            
        chapter_name = f"Chapter {i} {chapters[i-1]}"
        
        q_text = chapter_splits[i-1]
        a_text = chapter_splits[i]
        
        # Parse Questions from q_text
        # We need to only look at the end of q_text after any Answers from previous chapters.
        # But wait, we can just find all questions in q_text since it will only contain Chap i questions.
        # Actually, q_text contains Chap i-1 answers AND Chap i questions. 
        # But Chap i-1 answers are formatted differently (e.g., "1. (B) ...").
        # Questions are formatted as "1. text... (A) ... (B) ..."
        # So we can just extract questions. But to be safe, we can look for questions that have options.
        
        questions = {}
        # Find question blocks: a number, a dot, space, text, ending with a newline before the first option (A)
        # We will match everything between "\n[num]. " and the next "\n[num]. "
        q_matches = list(re.finditer(r'\n(\d+)\.\s+([\s\S]*?)(?=\n\d+\.\s+|$)', q_text))
        
        for match in q_matches:
            q_num = int(match.group(1))
            block = match.group(2)
            
            # Extract options from block
            options = []
            
            # Options start with \n(A) , \n(B) , etc. or just (A) at start of line
            opt_matches = list(re.finditer(r'\n\(([A-E])\)\s+([\s\S]*?)(?=\n\([A-E]\)\s+|$)', '\n' + block))
            
            if not opt_matches:
                continue
                
            # The stem is everything before the first option
            # Since we prepended \n to block for regex, we slice from 1
            first_opt_idx = opt_matches[0].start()
            if first_opt_idx == 0:
                # the whole block is options? no stem? skip or use previous?
                q_stem = ""
            else:
                q_stem = ('\n' + block)[:first_opt_idx].strip()
            
            for o_match in opt_matches:
                letter = o_match.group(1)
                opt_text = o_match.group(2).strip()
                options.append({"letter": letter, "text": opt_text})
                
            if len(options) > 1:
                questions[q_num] = {
                    "question": q_stem,
                    "options": options,
                    "chapterSource": chapter_name
                }
            
        # Parse Answers from a_text
        # They look like: \n1.  (B) The patient's...
        answers_dict = {}
        # we only care about the answers block before the NEXT chapter's questions start.
        # we can just regex the whole a_text, it might match next chapter questions but those don't have (A) in the first line usually,
        # wait, the answer is \n1. (B) text...
        a_matches = re.finditer(r'\n(\d+)\.\s+\(([A-E])\)\s+([\s\S]*?)(?=\n\d+\.\s+\([A-E]\)\s+|$|\n\d+\.\s+[A-Z])', a_text)
        for match in a_matches:
            a_num = int(match.group(1))
            correct_letter = match.group(2)
            explanation = match.group(3).strip()
            answers_dict[a_num] = {
                "correct_letter": correct_letter,
                "explanation": explanation
            }
            
        # Combine
        matched_count = 0
        for q_num in questions.keys():
            if q_num in answers_dict:
                q = questions[q_num]
                ans_data = answers_dict[q_num]
                
                correct_text = ""
                for opt in q["options"]:
                    if opt["letter"] == ans_data["correct_letter"]:
                        correct_text = f"{opt['letter']}) {opt['text']}"
                        break
                
                q["correctAnswer"] = correct_text if correct_text else ans_data["correct_letter"]
                q["explanation"] = ans_data["explanation"].replace('\n', ' ')
                
                results.append(q)
                matched_count += 1
                
        print(f"Chapter {i}: extracted {matched_count} questions.")

    with open('mcgraw_parsed.json', 'w', encoding='utf-8') as f:
        json.dump(results, f, indent=2)
        
    print(f"Total parsed questions: {len(results)}")

parse_book(text)
