// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title EduLoan - Decentralized Education Loan System
 * @notice Smart contract for managing education loans on Mantle Network
 * @dev Implements loan application, approval, disbursement, and repayment with installments
 */
contract EduLoan {

    // ========== STRUCTS ==========

    struct Loan {
        uint256 loanId;
        address borrower;
        uint256 amount;
        uint256 interestRate; 
        uint256 duration; 
        uint256 installmentAmount;
        uint256 totalRepayable;
        uint256 paidAmount;
        uint256 disbursementTime;
        uint256 nextPaymentDue;
        uint256 installmentsPaid;
        LoanStatus status;
        string purpose; 
    }

    // ========== ENUMS ==========

    enum LoanStatus {
        Pending,      // Menunggu persetujuan
        Approved,     // Disetujui tapi belum dicairkan
        Disbursed,    // Sudah dicairkan
        Repaying,     // Dalam proses pembayaran
        Completed,    // Lunas
        Rejected,     // Ditolak
        Defaulted     // Gagal bayar
    }

    // ========== STATE VARIABLES ==========

    address public admin;
    uint256 public loanCounter;
    uint256 public constant INSTALLMENT_PERIOD = 30 days;
    uint256 public constant LATE_PAYMENT_PENALTY = 200; // 2% penalty
    uint256 public contractBalance;

    // Mappings
    mapping(uint256 => Loan) public loans;
    mapping(address => uint256[]) public borrowerLoans;
    mapping(address => bool) public isAdmin;

    // Array untuk tracking semua loan IDs
    uint256[] public allLoanIds;

    // ========== EVENTS ==========

    event LoanRequested(
        uint256 indexed loanId,
        address indexed borrower,
        uint256 amount,
        uint256 interestRate,
        uint256 duration,
        string purpose
    );

    event LoanApproved(
        uint256 indexed loanId,
        address indexed admin,
        uint256 timestamp
    );

    event LoanRejected(
        uint256 indexed loanId,
        address indexed admin,
        string reason,
        uint256 timestamp
    );

    event LoanDisbursed(
        uint256 indexed loanId,
        address indexed borrower,
        uint256 amount,
        uint256 timestamp
    );

    event InstallmentPaid(
        uint256 indexed loanId,
        address indexed borrower,
        uint256 amount,
        uint256 installmentNumber,
        uint256 remainingAmount,
        uint256 timestamp
    );

    event LoanCompleted(
        uint256 indexed loanId,
        address indexed borrower,
        uint256 timestamp
    );

    event LoanDefaulted(
        uint256 indexed loanId,
        address indexed borrower,
        uint256 missedPayments,
        uint256 timestamp
    );

    event AdminAdded(address indexed newAdmin, address indexed addedBy);
    event AdminRemoved(address indexed removedAdmin, address indexed removedBy);
    event FundsDeposited(address indexed depositor, uint256 amount);
    event FundsWithdrawn(address indexed admin, uint256 amount);

    // ========== MODIFIERS ==========

    modifier onlyAdmin() {
        require(isAdmin[msg.sender], "Only admin can perform this action");
        _;
    }

    modifier onlyBorrower(uint256 _loanId) {
        require(loans[_loanId].borrower == msg.sender, "Only borrower can perform this action");
        _;
    }

    modifier loanExists(uint256 _loanId) {
        require(_loanId > 0 && _loanId <= loanCounter, "Loan does not exist");
        _;
    }

    modifier validAmount(uint256 _amount) {
        require(_amount > 0, "Amount must be greater than 0");
        _;
    }

    // ========== CONSTRUCTOR ==========

    constructor() {
        admin = msg.sender;
        isAdmin[msg.sender] = true;
        loanCounter = 0;
    }

    // ========== ADMIN FUNCTIONS ==========

    /**
     * @notice Menambahkan admin baru
     * @param _newAdmin Alamat admin baru
     */
    function addAdmin(address _newAdmin) external onlyAdmin {
        require(_newAdmin != address(0), "Invalid address");
        require(!isAdmin[_newAdmin], "Already an admin");

        isAdmin[_newAdmin] = true;
        emit AdminAdded(_newAdmin, msg.sender);
    }

    /**
     * @notice Menghapus admin
     * @param _admin Alamat admin yang akan dihapus
     */
    function removeAdmin(address _admin) external onlyAdmin {
        require(_admin != address(0), "Invalid address");
        require(_admin != admin, "Cannot remove primary admin");
        require(isAdmin[_admin], "Not an admin");

        isAdmin[_admin] = false;
        emit AdminRemoved(_admin, msg.sender);
    }

    /**
     * @notice Menyetujui aplikasi pinjaman
     * @param _loanId ID pinjaman
     */
    function approveLoan(uint256 _loanId)
        external
        onlyAdmin
        loanExists(_loanId)
    {
        Loan storage loan = loans[_loanId];
        require(loan.status == LoanStatus.Pending, "Loan is not pending");
        require(contractBalance >= loan.amount, "Insufficient contract balance");

        loan.status = LoanStatus.Approved;
        emit LoanApproved(_loanId, msg.sender, block.timestamp);
    }

    /**
     * @notice Menolak aplikasi pinjaman
     * @param _loanId ID pinjaman
     * @param _reason Alasan penolakan
     */
    function rejectLoan(uint256 _loanId, string calldata _reason)
        external
        onlyAdmin
        loanExists(_loanId)
    {
        Loan storage loan = loans[_loanId];
        require(loan.status == LoanStatus.Pending, "Loan is not pending");

        loan.status = LoanStatus.Rejected;
        emit LoanRejected(_loanId, msg.sender, _reason, block.timestamp);
    }

    /**
     * @notice Mencairkan pinjaman yang sudah disetujui
     * @param _loanId ID pinjaman
     */
    function disburseLoan(uint256 _loanId)
        external
        onlyAdmin
        loanExists(_loanId)
    {
        Loan storage loan = loans[_loanId];
        require(loan.status == LoanStatus.Approved, "Loan must be approved first");
        require(contractBalance >= loan.amount, "Insufficient contract balance");

        loan.status = LoanStatus.Disbursed;
        loan.disbursementTime = block.timestamp;
        loan.nextPaymentDue = block.timestamp + INSTALLMENT_PERIOD;

        contractBalance -= loan.amount;

        // Transfer dana ke borrower
        (bool success, ) = payable(loan.borrower).call{value: loan.amount}("");
        require(success, "Transfer failed");

        emit LoanDisbursed(_loanId, loan.borrower, loan.amount, block.timestamp);
    }

    /**
     * @notice Menandai pinjaman sebagai gagal bayar
     * @param _loanId ID pinjaman
     */
    function markAsDefaulted(uint256 _loanId)
        external
        onlyAdmin
        loanExists(_loanId)
    {
        Loan storage loan = loans[_loanId];
        require(
            loan.status == LoanStatus.Disbursed || loan.status == LoanStatus.Repaying,
            "Loan must be active"
        );
        require(block.timestamp > loan.nextPaymentDue + (30 days), "Not yet defaulted");

        loan.status = LoanStatus.Defaulted;
        uint256 missedPayments = loan.duration - loan.installmentsPaid;

        emit LoanDefaulted(_loanId, loan.borrower, missedPayments, block.timestamp);
    }

    /**
     * @notice Menarik dana dari kontrak
     * @param _amount Jumlah yang akan ditarik
     */
    function withdrawFunds(uint256 _amount)
        external
        onlyAdmin
        validAmount(_amount)
    {
        require(contractBalance >= _amount, "Insufficient balance");

        contractBalance -= _amount;

        (bool success, ) = payable(msg.sender).call{value: _amount}("");
        require(success, "Withdrawal failed");

        emit FundsWithdrawn(msg.sender, _amount);
    }

    // ========== BORROWER FUNCTIONS ==========

    /**
     * @notice Mengajukan pinjaman pendidikan
     * @param _amount Jumlah pinjaman
     * @param _interestRate Tingkat bunga (dalam basis points)
     * @param _duration Durasi pinjaman dalam bulan
     * @param _purpose Tujuan pinjaman
     */
    function requestLoan(
        uint256 _amount,
        uint256 _interestRate,
        uint256 _duration,
        string calldata _purpose
    )
        external
        validAmount(_amount)
    {
        require(_duration > 0 && _duration <= 120, "Duration must be between 1-120 months");
        require(_interestRate <= 5000, "Interest rate too high (max 50%)");
        require(bytes(_purpose).length > 0, "Purpose required");

        loanCounter++;
        uint256 loanId = loanCounter;

        // Hitung total yang harus dibayar
        uint256 interest = (_amount * _interestRate) / 10000;
        uint256 totalRepayable = _amount + interest;
        uint256 installmentAmount = totalRepayable / _duration;

        loans[loanId] = Loan({
            loanId: loanId,
            borrower: msg.sender,
            amount: _amount,
            interestRate: _interestRate,
            duration: _duration,
            installmentAmount: installmentAmount,
            totalRepayable: totalRepayable,
            paidAmount: 0,
            disbursementTime: 0,
            nextPaymentDue: 0,
            installmentsPaid: 0,
            status: LoanStatus.Pending,
            purpose: _purpose
        });

        borrowerLoans[msg.sender].push(loanId);
        allLoanIds.push(loanId);

        emit LoanRequested(
            loanId,
            msg.sender,
            _amount,
            _interestRate,
            _duration,
            _purpose
        );
    }

    /**
     * @notice Membayar cicilan pinjaman
     * @param _loanId ID pinjaman
     */
    function payInstallment(uint256 _loanId)
        external
        payable
        loanExists(_loanId)
        onlyBorrower(_loanId)
    {
        Loan storage loan = loans[_loanId];
        require(
            loan.status == LoanStatus.Disbursed || loan.status == LoanStatus.Repaying,
            "Loan not active"
        );
        require(msg.value > 0, "Payment amount must be greater than 0");

        uint256 remainingAmount = loan.totalRepayable - loan.paidAmount;
        require(remainingAmount > 0, "Loan already paid");

        // Update loan dengan status Repaying jika ini pembayaran pertama
        if (loan.status == LoanStatus.Disbursed) {
            loan.status = LoanStatus.Repaying;
        }

        // Hitung penalty jika terlambat
        uint256 paymentAmount = msg.value;
        if (block.timestamp > loan.nextPaymentDue) {
            uint256 penalty = (loan.installmentAmount * LATE_PAYMENT_PENALTY) / 10000;
            require(msg.value >= penalty, "Must pay late penalty");
        }

        loan.paidAmount += paymentAmount;
        loan.installmentsPaid++;
        loan.nextPaymentDue = block.timestamp + INSTALLMENT_PERIOD;

        contractBalance += paymentAmount;

        remainingAmount = loan.totalRepayable - loan.paidAmount;

        emit InstallmentPaid(
            _loanId,
            msg.sender,
            paymentAmount,
            loan.installmentsPaid,
            remainingAmount,
            block.timestamp
        );

        // Cek apakah pinjaman sudah lunas
        if (loan.paidAmount >= loan.totalRepayable) {
            loan.status = LoanStatus.Completed;
            emit LoanCompleted(_loanId, msg.sender, block.timestamp);
        }
    }

    // ========== VIEW FUNCTIONS ==========

    /**
     * @notice Mendapatkan detail pinjaman
     * @param _loanId ID pinjaman
     */
    function getLoanDetails(uint256 _loanId)
        external
        view
        loanExists(_loanId)
        returns (Loan memory)
    {
        return loans[_loanId];
    }

    /**
     * @notice Mendapatkan semua pinjaman borrower
     * @param _borrower Alamat borrower
     */
    function getBorrowerLoans(address _borrower)
        external
        view
        returns (uint256[] memory)
    {
        return borrowerLoans[_borrower];
    }

    /**
     * @notice Mendapatkan jumlah total pinjaman
     */
    function getTotalLoans() external view returns (uint256) {
        return loanCounter;
    }

    /**
     * @notice Mendapatkan semua ID pinjaman
     */
    function getAllLoanIds() external view returns (uint256[] memory) {
        return allLoanIds;
    }

    /**
     * @notice Menghitung sisa pembayaran
     * @param _loanId ID pinjaman
     */
    function getRemainingAmount(uint256 _loanId)
        external
        view
        loanExists(_loanId)
        returns (uint256)
    {
        Loan memory loan = loans[_loanId];
        return loan.totalRepayable - loan.paidAmount;
    }

    /**
     * @notice Cek apakah pembayaran terlambat
     * @param _loanId ID pinjaman
     */
    function isPaymentLate(uint256 _loanId)
        external
        view
        loanExists(_loanId)
        returns (bool)
    {
        Loan memory loan = loans[_loanId];
        if (loan.status != LoanStatus.Disbursed && loan.status != LoanStatus.Repaying) {
            return false;
        }
        return block.timestamp > loan.nextPaymentDue;
    }

    /**
     * @notice Mendapatkan penalty untuk pembayaran terlambat
     * @param _loanId ID pinjaman
     */
    function getLatePenalty(uint256 _loanId)
        external
        view
        loanExists(_loanId)
        returns (uint256)
    {
        Loan memory loan = loans[_loanId];
        if (block.timestamp <= loan.nextPaymentDue) {
            return 0;
        }
        return (loan.installmentAmount * LATE_PAYMENT_PENALTY) / 10000;
    }

    // ========== PAYABLE FUNCTIONS ==========

    /**
     * @notice Menerima deposit untuk dana pinjaman
     */
    receive() external payable {
        contractBalance += msg.value;
        emit FundsDeposited(msg.sender, msg.value);
    }

    /**
     * @notice Fallback function
     */
    fallback() external payable {
        contractBalance += msg.value;
        emit FundsDeposited(msg.sender, msg.value);
    }
}
