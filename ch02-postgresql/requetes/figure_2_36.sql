SELECT nom, maintenance_mensuelle FROM activités WHERE maintenance_mensuelle >= ALL (SELECT maintenance_mensuelle FROM activités);
