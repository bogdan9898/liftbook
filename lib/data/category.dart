/// The kind of equipment a machine is. Stored in the database by [name], so
/// renaming a value needs a migration; reordering is safe.
enum MachineCategory {
  cables('Cables'),
  weight('Weight'),
  dumbbells('Dumbbells');

  const MachineCategory(this.label);

  final String label;
}
