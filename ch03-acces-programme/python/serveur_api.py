"""Petite API Web locale pour la section 3.10.6 : GET /evenements?page=N."""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

NOMS = ["Tournoi de tennis", "Atelier de yoga", "Cours de natation",
        "Soirée de badminton", "Marche en forêt"]
EVENEMENTS = [{"id": i, "nom": NOMS[(i - 1) % 5], "date": f"2023-10-{i:02d}",
               "places": 10 + i % 4, "lieu": {"salle": f"S{1 + i % 3}"}}
              for i in range(1, 13)]

class Gestionnaire(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlparse(self.path)
        if url.path != "/evenements":
            self.send_error(404)
            return
        page = max(1, int(parse_qs(url.query).get("page", ["1"])[0]))
        debut = (page - 1) * 5
        corps = json.dumps({
            "donnees": EVENEMENTS[debut:debut + 5],
            "suivante": page + 1 if debut + 5 < len(EVENEMENTS) else None,
        }, ensure_ascii=False).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        self.wfile.write(corps)

if __name__ == "__main__":
    print("API à l'écoute sur http://localhost:8000/evenements (Ctrl+C pour arrêter)")
    ThreadingHTTPServer(("127.0.0.1", 8000), Gestionnaire).serve_forever()
