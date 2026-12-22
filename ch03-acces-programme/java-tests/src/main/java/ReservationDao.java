import java.util.List;

public interface ReservationDao {
  void enregistrer(Reservation r);
  List<Reservation> parMembre(int membre);
}
