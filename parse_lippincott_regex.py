import re
import json

text = open('lippincott_full.txt', 'r', encoding='utf-8').read()

chapters = [
    "Perioperative Evaluation and Management",
    "Airway Management",
    "Anesthesia Machine",
    "Patient Monitoring",
    "Fluid Management and Blood Transfusion",
    "Anesthetic Pharmacology",
    "Spinal and Epidural Anesthesia",
    "Peripheral Nerve Blocks",
    "Pain Management",
    "Orthopedic Anesthesia",
    "Cardiovascular Anesthesia",
    "Thoracic Anesthesia",
    "Neuroanesthesia",
    "Gastrointestinal, Liver, and Renal Diseases",
    "Endocrine Diseases",
    "Ophthalmic, Ear, Nose, and Throat Surgery",
    "Obstetric Anesthesia",
    "Pediatric Anesthesia",
    "Critical Care",
    "Postoperative Anesthesia Care",
    "Miscellaneous Topics"
]

# Clean up text a bit (remove page numbers if any, though PyPDF2 might not have them as cleanly, wait I didn't add "--- PAGE ---" in the final extraction)
# Actually my final extraction was just ''.join([p.extract_text() for p in reader.pages])
# Page headers might have page numbers or chapter titles.

# We will split the text by "CHAPTER "
# Let's use a regex to find all questions and answers.

def parse_book(text):
    results = []
    
    # Try to find all sections
    # A chapter section starts somewhere after the previous chapter answers, and ends at "CHAPTER X ANSWERS"
    chapter_splits = re.split(r'CHAPTER \d+ ANSWERS', text)
    
    if len(chapter_splits) < 22:
        print(f"Only found {len(chapter_splits)} chapter splits. Parsing may fail.")
    
    for i in range(1, 22):
        if i >= len(chapter_splits):
            break
            
        chapter_name = f"Chapter {i} {chapters[i-1]}"
        
        # The questions for Chapter i are in chapter_splits[i-1] (after the end of Chapter i-1 answers)
        # We need to extract just the questions from chapter_splits[i-1].
        # The end of Chapter i-1 answers is where Chapter i starts.
        # But for i=1, chapter_splits[0] contains the intro and Chapter 1 questions.
        q_text = chapter_splits[i-1]
        a_text = chapter_splits[i] # This contains Chapter i answers, and then Chapter i+1 questions.
        
        # We need to isolate just the answers for Chapter i from a_text.
        # The answers end where the next chapter questions begin.
        # Questions usually begin with "    1.   "
        # We can split a_text by looking for the start of the next chapter's questions, or just parse all answers.
        
        # Parse Questions
        q_pattern = r'\n\s*(\d+)\.\s+(.*?)(?=\n\s*\d+\.\s+[A-Z][a-z]|\n\s*[A-E]\.\s+|\Z)'
        
        # We need a robust way to parse questions.
        # Let's find all question blocks: number, then text, then options.
        questions = {}
        for match in re.finditer(r'\n\s*(\d+)\.\s+([\s\S]*?)(?=\n\s*\d+\.\s+|$)', q_text):
            q_num = int(match.group(1))
            block = match.group(2)
            
            # Extract options from block
            options = []
            q_stem = ""
            
            opt_matches = list(re.finditer(r'(?:\n\s*|\s{2,})([A-E])\.\s+([\s\S]*?)(?=(?:\n\s*|\s{2,})[A-E]\.\s+|$)', block))
            
            if not opt_matches:
                continue
                
            q_stem = block[:opt_matches[0].start()].strip()
            
            for o_match in opt_matches:
                letter = o_match.group(1)
                opt_text = o_match.group(2).strip()
                options.append({"letter": letter, "text": opt_text})
                
            questions[q_num] = {
                "question": q_stem,
                "options": options,
                "chapterSource": chapter_name
            }
            
        # Parse Answers
        # Answers format: \n\s*(\d+)\.\s+([A-E])\.\s+([\s\S]*?)(?=\n\s*\d+\.\s+[A-E]\.\s+|$)
        answers_dict = {}
        for match in re.finditer(r'\n\s*(\d+)\.\s+([A-E])\.\s+([\s\S]*?)(?=\n\s*\d+\.\s+[A-E]\.\s+|$)', a_text):
            a_num = int(match.group(1))
            correct_letter = match.group(2)
            explanation = match.group(3).strip()
            answers_dict[a_num] = {
                "correct_letter": correct_letter,
                "explanation": explanation
            }
            
        # Combine
        for q_num in questions.keys():
            if q_num in answers_dict:
                q = questions[q_num]
                ans_data = answers_dict[q_num]
                
                # Format correct answer
                correct_text = ""
                for opt in q["options"]:
                    if opt["letter"] == ans_data["correct_letter"]:
                        correct_text = f"{opt['letter']}) {opt['text']}"
                        break
                
                q["correctAnswer"] = correct_text if correct_text else ans_data["correct_letter"]
                q["explanation"] = ans_data["explanation"].replace('\n', ' ')
                
                results.append(q)

    with open('lippincott_parsed.json', 'w', encoding='utf-8') as f:
        json.dump(results, f, indent=2)
        
    print(f"Total parsed questions: {len(results)}")

parse_book(text)
