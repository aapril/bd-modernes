// Section 3.4.1 : ADO.NET (Npgsql) et Entity Framework Core
using Microsoft.EntityFrameworkCore;
using Npgsql;

var url = Environment.GetEnvironmentVariable("CLUB_DB")
    ?? "Host=localhost;Port=5432;Database=club;"
     + "Username=postgres;Password=MotDePasse123";

Console.WriteLine("--- ADO.NET ---");
await using var source = NpgsqlDataSource.Create(url);  // bassin
await using var cmd = source.CreateCommand(
    "SELECT nom, coût_pour_membre FROM activités "
  + "WHERE coût_pour_membre < $1 ORDER BY nom");
cmd.Parameters.Add(new NpgsqlParameter<decimal> { TypedValue = 10m });
await using (var lecteur = await cmd.ExecuteReaderAsync())
{
    while (await lecteur.ReadAsync())
        Console.WriteLine(
            $"{lecteur.GetString(0),-28} {lecteur.GetDecimal(1),8:F2}");
}

Console.WriteLine("--- Entity Framework Core ---");
await using var db = new ClubContext(url);
var requete = db.Activites
    .Where(a => a.CoutPourMembre < 10m)
    .OrderBy(a => a.Nom);
Console.WriteLine(requete.ToQueryString());          // SQL produit
var activites = await requete.ToListAsync();
Console.WriteLine($"{activites.Count} objets Activite");

class Activite
{
    public int Numero { get; set; }
    public string Nom { get; set; } = "";
    public decimal CoutPourMembre { get; set; }
}

class ClubContext(string url) : DbContext
{
    public DbSet<Activite> Activites => Set<Activite>();

    protected override void OnConfiguring(DbContextOptionsBuilder o)
        => o.UseNpgsql(url);

    protected override void OnModelCreating(ModelBuilder m)
        => m.Entity<Activite>(e =>
        {
            e.ToTable("activités");
            e.HasKey(a => a.Numero);
            e.Property(a => a.Numero).HasColumnName("numéro_activité");
            e.Property(a => a.Nom).HasColumnName("nom");
            e.Property(a => a.CoutPourMembre)
                .HasColumnName("coût_pour_membre");
        });
}
