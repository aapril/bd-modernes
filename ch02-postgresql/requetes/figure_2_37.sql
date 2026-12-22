SELECT nom, coût_pour_invités FROM activités WHERE coût_pour_invités > ANY (SELECT coût_pour_membre FROM activités);
