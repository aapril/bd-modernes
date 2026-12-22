# Serveur MCP pour la base du club sportif (section 3.13)

Il faut le conteneur pg-club du chapitre 2, démarré, et Python 3.12 ou plus récent.

Depuis le dossier ch03-acces-programme :

    docker exec -i pg-club psql -U postgres -d club < agent-mcp/role_agent.sql
    python3 -m venv .venv && source .venv/bin/activate
    pip install -r agent-mcp/requirements.txt
    cd agent-mcp
    export CLUB_DSN="postgresql://agent_lecture:MotDePasse123@localhost:5432/club"
    python client_essai.py

Le programme client_essai.py joue le rôle de l’hôte : il liste les outils du serveur, puis appelle reservations_du_membre pour le membre 1.

Le mot de passe est celui de l’environnement pédagogique. Ne l’utilisez pas ailleurs.
