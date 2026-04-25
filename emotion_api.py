import cv2
from deepface import DeepFace
import pandas as pd
from datetime import datetime
import os
import threading
from fastapi import FastAPI
import uvicorn

# 1. SETUP API
api = FastAPI()
CSV_NAME = "classroom_data_log.csv"
GALLERY = "student_gallery"
latest_res = {"Student_ID": "Initializing", "Emotion": "Waiting", "Confidence": 0}

if not os.path.exists(CSV_NAME):
    pd.DataFrame(columns=['Student_ID', 'Time', 'Emotion', 'Confidence', 'Lecture_ID']).to_csv(CSV_NAME, index=False)

# 2. API ENDPOINT (For R Dashboard)
@api.get("/capture")
def get_latest():
    return latest_res

def run_server():
    """Runs the FastAPI server in a background thread"""
    uvicorn.run(api, host="0.0.0.0", port=8001, log_level="error")

# 3. THE MAIN CAMERA LOOP (Must run on the main thread for Mac)
def start_monitor():
    global latest_res
    # On Mac, 0 is usually FaceTime Camera, 1 is usually iPhone
    camera = cv2.VideoCapture(0) 
    print("AI Monitor starting... Please wait 30-60 seconds.")
    
    while True:
        ret, frame = camera.read()
        if not ret: continue

        try:
            # Detect Emotion & Identity
            results = DeepFace.analyze(frame, actions=['emotion'], enforce_detection=False, silent=True)
            res = results[0]
            
            # Attendance logic
            try:
                ident = DeepFace.find(frame, db_path=GALLERY, enforce_detection=False, silent=True)
                name = os.path.basename(ident[0]['identity'][0]).split('.')[0] if not ident[0].empty else "Unknown"
            except:
                name = "Unknown"

            emo = res['dominant_emotion'].capitalize()
            conf = round(res['emotion'][res['dominant_emotion']] / 100, 2)
            
            # Update values for R
            latest_res = {"Student_ID": name, "Emotion": emo, "Confidence": conf}
            
            # Save to CSV
            new_row = [name, datetime.now().strftime("%H:%M:%S"), emo, conf, "L1"]
            pd.DataFrame([new_row]).to_csv(CSV_NAME, mode='a', header=False, index=False)

            # Draw UI
            cv2.rectangle(frame, (res['region']['x'], res['region']['y']), 
                         (res['region']['x']+res['region']['w'], res['region']['y']+res['region']['h']), (0, 255, 0), 2)
            cv2.putText(frame, f"{name}: {emo}", (50, 50), cv2.FONT_HERSHEY_SIMPLEX, 1, (0, 255, 0), 2)
            
        except Exception as e:
            pass

        cv2.imshow('AI MONITOR (Press q to quit)', frame)
        if cv2.waitKey(1) & 0xFF == ord('q'): 
            break

    camera.release()
    cv2.destroyAllWindows()

if __name__ == "__main__":
    # Start the Server in the background
    server_thread = threading.Thread(target=run_server, daemon=True)
    server_thread.start()
    
    # Start the Camera Window on the MAIN thread
    start_monitor()