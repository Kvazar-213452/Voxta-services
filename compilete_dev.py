import subprocess
import threading
import time

def run_service(path, command):
    process = subprocess.Popen(command, cwd=path, shell=True)
    process.wait()

type = int(input("Type: "))

# ⣾⡇⣿⣿⡇⣾⣿⣿⣿⣿⣿⣿⣿⣿⣄⢻⣦⡀⠁⢸⡌⠻⣿⣿⣿⡽⣿⣿
# ⡇⣿⠹⣿⡇⡟⠛⣉⠁⠉⠉⠻⡿⣿⣿⣿⣿⣿⣦⣄⡉⠂⠈⠙⢿⣿⣝⣿
# ⠤⢿⡄⠹⣧⣷⣸⡇⠄⠄⠲⢰⣌⣾⣿⣿⣿⣿⣿⣿⣶⣤⣤⡀⠄⠈⠻⢮
# ⠄⢸⣧⠄⢘⢻⣿⡇⢀⣀⠄⣸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣧⡀⠄⢀
# ⠄⠈⣿⡆⢸⣿⣿⣿⣬⣭⣴⣿⣿⣿⣿⣿⣿⣿⣯⠝⠛⠛⠙⢿⡿⠃⠄⢸
# ⠄⠄⢿⣿⡀⣿⣿⣿⣾⣿⣿⣿⣿⣿⣿⣿⣿⣿⣷⣿⣿⣿⣿⡾⠁⢠⡇⢀
# ⠄⠄⢸⣿⡇⠻⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣏⣫⣻⡟⢀⠄⣿⣷⣾
# ⠄⠄⢸⣿⡇⠄⠈⠙⠿⣿⣿⣿⣮⣿⣿⣿⣿⣿⣿⣿⣿⡿⢠⠊⢀⡇⣿⣿
# ⠒⠤⠄⣿⡇⢀⡲⠄⠄⠈⠙⠻⢿⣿⣿⠿⠿⠟⠛⠋⠁⣰⠇⠄⢸⣿⣿⣿

if type == 0:
    subprocess.run(["git", "add", "-A"])

    name = input("Name: ")

    subprocess.run(["git", "commit", "-m", name])
    subprocess.run(["git", "push"])
if type == 1:
    services = [
        (r"global\friend_code", "mvn compile exec:java"),
        (r"global\authentication", "npm run dev"),
        (r"global\data", "go run main.go"),
        (r"mobile\crypto", "dart run main.dart"),
        (r"pc\crypto", "npm run dev"),
        (r"global\status", "mvn compile exec:java"),
        (r"global\traffic_jams", "mvn compile exec:java"),
    ]

    threads = []

    for path, cmd in services:
        t = threading.Thread(target=run_service, args=(path, cmd))
        t.start()
        threads.append(t)

    def delayed_chat():
        time.sleep(8)
        run_service(r"global\chat", "npm run dev")

    chat_thread = threading.Thread(target=delayed_chat)
    chat_thread.start()
    threads.append(chat_thread)

    for t in threads:
        t.join()