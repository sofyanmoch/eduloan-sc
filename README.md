# EduLoan - Sistem Pinjaman Pendidikan Terdesentralisasi

Sistem pinjaman pendidikan berbasis blockchain di Mantle Network yang memungkinkan mahasiswa mengajukan pinjaman dengan sistem cicilan terstruktur.

## Contract Address
https://sepolia.mantlescan.xyz/address/0x9F640Ef3B8a21beF8c6eE304a72a0aa2c098FEC8

## Fitur Utama

### 1. **Struct & Enum**
- `Loan` struct: Menyimpan detail lengkap pinjaman
- `LoanStatus` enum: 7 status (Pending, Approved, Disbursed, Repaying, Completed, Rejected, Defaulted)

### 2. **Access Control**
- `onlyAdmin`: Hanya admin yang bisa approve/reject/disburse
- `onlyBorrower`: Hanya peminjam yang bisa bayar cicilan
- Multi-admin support dengan fungsi addAdmin/removeAdmin

### 3. **Mapping & Array**
- `loans`: Mapping ID ke Loan details
- `borrowerLoans`: Track semua pinjaman per borrower
- `allLoanIds`: Array untuk iterasi semua pinjaman

### 4. **Events**
- `LoanRequested`: Saat pengajuan pinjaman
- `LoanApproved`/`LoanRejected`: Saat keputusan admin
- `LoanDisbursed`: Saat pencairan dana
- `InstallmentPaid`: Setiap pembayaran cicilan
- `LoanCompleted`: Saat pelunasan
- `LoanDefaulted`: Saat gagal bayar

### 5. **Payable Functions**
- `payInstallment()`: Bayar cicilan dengan ETH/MNT
- `receive()` & `fallback()`: Menerima deposit dana
- `disburseLoan()`: Cairkan dana ke borrower

### 6. **Time-based Logic**
- Periode cicilan: 30 hari
- Auto-calculate next payment due
- Late payment penalty: 2%
- Default detection (30 hari setelah jatuh tempo)

## Alur Penggunaan

### 1. Setup Kontrak
```solidity
// Deploy kontrak (deployer otomatis jadi admin)
EduLoan eduLoan = new EduLoan();

// Deposit dana ke kontrak
eduLoan.send{value: 100 ether}();
```

### 2. Mahasiswa Mengajukan Pinjaman
```solidity
// Parameters:
// - amount: 10 ETH/MNT
// - interestRate: 500 (5%)
// - duration: 12 bulan
// - purpose: "Biaya kuliah semester 5"

eduLoan.requestLoan(
    10 ether,
    500,
    12,
    "Biaya kuliah semester 5"
);
```

**Perhitungan:**
- Pinjaman: 10 ETH
- Bunga 5%: 0.5 ETH
- Total bayar: 10.5 ETH
- Cicilan per bulan: 0.875 ETH

### 3. Admin Review & Approve
```solidity
// Admin cek aplikasi
Loan memory loan = eduLoan.getLoanDetails(1);

// Approve pinjaman
eduLoan.approveLoan(1);

// Atau reject jika tidak sesuai
eduLoan.rejectLoan(1, "Dokumen tidak lengkap");
```

### 4. Admin Cairkan Dana
```solidity
// Setelah approved, cairkan dana ke mahasiswa
eduLoan.disburseLoan(1);
```

### 5. Mahasiswa Bayar Cicilan
```solidity
// Bayar cicilan setiap bulan
eduLoan.payInstallment{value: 0.875 ether}(1);

// Cek sisa pembayaran
uint256 remaining = eduLoan.getRemainingAmount(1);

// Cek apakah terlambat
bool isLate = eduLoan.isPaymentLate(1);

// Jika terlambat, cek penalty
uint256 penalty = eduLoan.getLatePenalty(1);
```

## Fungsi-Fungsi Penting

### Admin Functions
| Fungsi | Deskripsi |
|--------|-----------|
| `addAdmin(address)` | Tambah admin baru |
| `removeAdmin(address)` | Hapus admin |
| `approveLoan(uint256)` | Setujui pinjaman |
| `rejectLoan(uint256, string)` | Tolak pinjaman |
| `disburseLoan(uint256)` | Cairkan dana |
| `markAsDefaulted(uint256)` | Tandai gagal bayar |
| `withdrawFunds(uint256)` | Tarik dana kontrak |

### Borrower Functions
| Fungsi | Deskripsi |
|--------|-----------|
| `requestLoan(...)` | Ajukan pinjaman |
| `payInstallment(uint256)` | Bayar cicilan |

### View Functions
| Fungsi | Deskripsi |
|--------|-----------|
| `getLoanDetails(uint256)` | Detail pinjaman |
| `getBorrowerLoans(address)` | Semua pinjaman borrower |
| `getTotalLoans()` | Total pinjaman |
| `getAllLoanIds()` | Array semua ID |
| `getRemainingAmount(uint256)` | Sisa pembayaran |
| `isPaymentLate(uint256)` | Cek keterlambatan |
| `getLatePenalty(uint256)` | Hitung penalty |

## Status Pinjaman

```
Pending → Approved → Disbursed → Repaying → Completed
   ↓                                ↓
Rejected                        Defaulted
```

## Keamanan & Validasi

1. **Access Control**: Modifier memastikan hanya pihak berwenang yang bisa eksekusi
2. **Input Validation**:
   - Amount > 0
   - Duration 1-120 bulan
   - Interest rate max 50%
3. **Reentrancy Protection**: Menggunakan pattern checks-effects-interactions
4. **Balance Tracking**: Contract balance ditrack terpisah dari address balance

## RWA (Real World Asset) Integration

Smart contract ini mendemonstrasikan **Debt Tokenization**, salah satu use case RWA terbesar:

- **Pinjaman sebagai Asset**: Setiap loan bisa di-tokenize
- **Verifiable on-chain**: Semua status & pembayaran tercatat
- **Transparent**: Events memberikan audit trail lengkap
- **Composable**: Bisa diintegrasikan dengan protokol DeFi lain

### Potensi Pengembangan:
1. **NFT Loan Certificates**: Setiap pinjaman jadi NFT yang bisa ditransfer
2. **Secondary Market**: Trading debt instruments
3. **Collateralization**: Gunakan loan NFT sebagai collateral
4. **Credit Scoring**: On-chain reputation berdasarkan payment history

## Deployment di Mantle Network

### Mantle Testnet
```bash
# Install dependencies
npm install --save-dev hardhat @nomicfoundation/hardhat-toolbox

# Configure hardhat.config.js
networks: {
  mantleTestnet: {
    url: "https://rpc.testnet.mantle.xyz",
    chainId: 5001,
    accounts: [PRIVATE_KEY]
  }
}

# Deploy
npx hardhat run scripts/deploy.js --network mantleTestnet
```

### Mantle Mainnet
```javascript
mantleMainnet: {
  url: "https://rpc.mantle.xyz",
  chainId: 5000,
  accounts: [PRIVATE_KEY]
}
```
