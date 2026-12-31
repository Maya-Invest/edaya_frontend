bool reportCardIsGenerated(Map<String, dynamic> row) {
  final status = row['status'] as String?;
  return status == 'draft' || status == 'published';
}
