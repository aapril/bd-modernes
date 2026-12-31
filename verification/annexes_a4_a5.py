"""Aide de verif_annexes_a4_a5.sh : complète les travaux pratiques du chapitre 13 avec les solutions
des annexes A4 et A5, puis crée et interroge les vues CouchDB. Compatible avec Python 3.9."""
import json, os, subprocess, sys

ICI = os.path.dirname(os.path.abspath(__file__))
S = json.load(open(os.path.join(ICI, "annexes_a4_a5.json"), encoding="utf-8"))


def remplacer(fichier, debut, fin, code):
    s = open(fichier, encoding="utf-8").read()
    a = s.index(debut)
    b = s.index(fin, a) if fin else a
    open(fichier, "w", encoding="utf-8").write(s[:a] + code + "\n" + s[b:])


def completer(tmp):
    m = os.path.join(tmp, "tp-leveldb", "missions", "")
    remplacer(m + "mission_0_2.go", "    // TODO 1", "    // ====", S["mission_0_2"])
    remplacer(m + "mission_0_3.go", "    for i := 0; i < 100", "    // ====", S["mission_0_3"])
    remplacer(m + "mission_1_1.go", "        // ============ VOTRE CODE", None, S["mission_1_1"])
    c = os.path.join(tmp, "tp-couchdb", "pkg", "")
    remplacer(c + "cluster/cluster.go", "\tpartialReplications := ", "\t// Code de configuration", S["cluster"])
    remplacer(c + "conflict/resolver.go", "\tif // TODO - 1", "\t// ========== ZONE", S["resolver"])


def curl(*a):
    return subprocess.run(["curl", "-s"] + list(a), stdout=subprocess.PIPE, universal_newlines=True).stdout


def vues():
    base = "http://admin:ecommerce2024@localhost:5987/"
    for chemin, v in S["vues"].items():
        doc = {"_id": chemin.split("/", 1)[1], "views": v}
        ancien = json.loads(curl(base + chemin))
        if "_rev" in ancien:
            doc["_rev"] = ancien["_rev"]
        print(chemin, curl("-X", "PUT", base + chemin, "-H", "Content-Type: application/json", "-d", json.dumps(doc)).strip())


def commandes():
    echecs = 0
    for c in S["commandes"]:
        for essai in range(40):
            r = subprocess.run(["bash", "-c", c.replace("curl ", "curl -s ", 1)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
            if '"timeout"' in r.stdout or '"not_found"' in r.stdout or not r.stdout.rstrip().endswith("}"):
                subprocess.run(["sleep", "3"])
                continue
            break
        ok = r.returncode == 0 and '"rows":[' in r.stdout and '"error"' not in r.stdout
        echecs += not ok
        lignes = [x for x in r.stdout.strip().split("\n") if x.strip()]
        print(("  OK    " if ok else "  ÉCHEC ") + c.split("localhost:")[1][:4] + " " + c.split("_view/")[1].rstrip('"')[:75])
        for x in (lignes if len(lignes) <= 6 else lignes[:2] + ["... (%d lignes)" % len(lignes)] + lignes[-1:]):
            print("          " + x[:170])
    sys.exit(min(echecs, 100))


{"completer": lambda: completer(sys.argv[2]), "vues": vues, "commandes": commandes}[sys.argv[1]]()
