# Contributing to Lost&Found Mobile

## GitFlow-Lite Workflow

Repo ini menggunakan GitFlow-Lite dengan dua branch utama:

- **`main`**: produksi stabil, hanya diupdate saat milestone dengan tag versi
- **`develop`**: integrasi fitur dan perbaikan terbaru

Branch sementara:
- **`feature/<scope>/<deskripsi>`**: fitur baru
- **`fix/<scope>/<deskripsi>`**: perbaikan bug
- **`chore/<scope>/<deskripsi>`**: maintenance, refactor, dokumentasi

### Scope Mobile

Gunakan salah satu scope berikut:

- `ui` — tampilan, widget, theme, layout
- `auth` — login, SSO, token management
- `map` — location picker, GPS, building selection
- `report` — form laporan hilang/temuan, foto
- `claim` — ajukan claim, status claim
- `chat` — fitur chat real-time
- `notification` — push notification & FCM
- `repo` — repository pattern, data layer

Contoh: `feature/ui/report-detail`, `fix/auth/token-refresh`, `chore/map/location-permission`

## Alur Kerja

1. **Buat branch dari `develop`**
   ```bash
   git checkout develop
   git pull origin develop
   git checkout -b feature/map/location-picker
   ```

2. **Commit dengan Conventional Commits**
   Format: `<type>(<scope>): <subject>`
   
   Type: `feat`, `fix`, `chore`, `test`, `docs`, `refactor`
   
   Scope sama dengan scope branch. Contoh:
   ```
   feat(map): add building suggestions to location picker
   fix(report): validate photo upload before submit
   test(claim): add claim submission validation test
   ```

3. **Push dan buat Pull Request ke `develop`**
   ```bash
   git push -u origin feature/map/location-picker
   ```
   
   PR akan di-review, lalu **squash merge** ke `develop`.

4. **Merge `develop` ke `main` saat milestone**
   
   Dilakukan koordinator project saat fitur lengkap untuk rilis. Commit merge diberi tag versi:
   ```bash
   git checkout main
   git merge develop --no-ff
   git tag -a v0.3.0 -m "Release 0.3.0: SSO dan map picker"
   git push origin main --tags
   ```

## Rollback

- Untuk membatalkan commit di `develop`: `git revert <commit>`
- Untuk kembali ke versi stabil: `git checkout v0.2.0` atau `git reset --hard v0.2.0` (hati-hati, ini destructive)
- Tag versi tidak boleh dihapus atau diubah

## Testing

Jalankan test sebelum push:
```bash
flutter test
flutter analyze
```

## Branch Maintenance

- Branch feature/fix dihapus setelah merge ke `develop`
- Jangan push langsung ke `main`
- Jangan force push ke branch shared (`develop`, `main`)
