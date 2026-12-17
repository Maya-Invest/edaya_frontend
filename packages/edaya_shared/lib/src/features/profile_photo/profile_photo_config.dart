const defaultProfilePhotoMaxBytes = 1048576;
const profilePhotoExportSize = 640;
const profilePhotoJpegMime = 'image/jpeg';
const profilePhotoFileName = 'profile.jpg';

/// Fallback for offline previews and encoder tests. Live uploads fetch school policy.
int profilePhotoMaxBytes() => defaultProfilePhotoMaxBytes;

class ProfilePhotoTooLargeException implements Exception {
  const ProfilePhotoTooLargeException();
}
