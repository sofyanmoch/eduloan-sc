// Interaksi dengan deployed EduLoan contract
// Usage: npx hardhat run interact.js --network mantleTestnet

const hre = require("hardhat");

// Ganti dengan address contract yang sudah deploy
const CONTRACT_ADDRESS = process.env.EDULOAN_ADDRESS || "YOUR_CONTRACT_ADDRESS_HERE";

async function main() {
  console.log("\n" + "=".repeat(60));
  console.log("🎓 EduLoan Interaction Script");
  console.log("=".repeat(60) + "\n");

  // Get signers
  const [admin, borrower] = await hre.ethers.getSigners();
  console.log("👤 Admin address:", admin.address);
  console.log("🎓 Borrower address:", borrower.address);

  // Connect to deployed contract
  const EduLoan = await hre.ethers.getContractFactory("EduLoan");
  const eduLoan = EduLoan.attach(CONTRACT_ADDRESS);
  console.log("📄 Contract address:", await eduLoan.getAddress());

  // Check contract balance
  const contractBalance = await eduLoan.contractBalance();
  console.log("💰 Contract balance:", hre.ethers.formatEther(contractBalance), "MNT\n");

  // ========== SCENARIO 1: Request Loan ==========
  console.log("📋 SCENARIO 1: Student Requests Loan");
  console.log("-".repeat(60));

  const loanAmount = hre.ethers.parseEther("5"); // 5 MNT
  const interestRate = 500; // 5%
  const duration = 12; // 12 bulan
  const purpose = "Biaya kuliah semester 5 - Teknik Informatika";

  console.log("Requesting loan with:");
  console.log("  Amount:", hre.ethers.formatEther(loanAmount), "MNT");
  console.log("  Interest Rate:", interestRate / 100, "%");
  console.log("  Duration:", duration, "months");
  console.log("  Purpose:", purpose);

  const requestTx = await eduLoan.connect(borrower).requestLoan(
    loanAmount,
    interestRate,
    duration,
    purpose
  );
  await requestTx.wait();
  console.log("✅ Loan requested! Transaction:", requestTx.hash);

  const totalLoans = await eduLoan.getTotalLoans();
  const loanId = Number(totalLoans);
  console.log("📝 Loan ID:", loanId, "\n");

  // Get loan details
  const loan = await eduLoan.getLoanDetails(loanId);
  console.log("Loan Details:");
  console.log("  Status:", getLoanStatusName(loan.status));
  console.log("  Total Repayable:", hre.ethers.formatEther(loan.totalRepayable), "MNT");
  console.log("  Installment Amount:", hre.ethers.formatEther(loan.installmentAmount), "MNT");
  console.log("");

  // ========== SCENARIO 2: Admin Approves Loan ==========
  console.log("📋 SCENARIO 2: Admin Reviews & Approves Loan");
  console.log("-".repeat(60));

  const approveTx = await eduLoan.connect(admin).approveLoan(loanId);
  await approveTx.wait();
  console.log("✅ Loan approved! Transaction:", approveTx.hash);

  const loanAfterApproval = await eduLoan.getLoanDetails(loanId);
  console.log("  New Status:", getLoanStatusName(loanAfterApproval.status));
  console.log("");

  // ========== SCENARIO 3: Admin Disburses Loan ==========
  console.log("📋 SCENARIO 3: Admin Disburses Loan");
  console.log("-".repeat(60));

  const borrowerBalanceBefore = await hre.ethers.provider.getBalance(borrower.address);
  console.log("Borrower balance before:", hre.ethers.formatEther(borrowerBalanceBefore), "MNT");

  const disburseTx = await eduLoan.connect(admin).disburseLoan(loanId);
  await disburseTx.wait();
  console.log("✅ Loan disbursed! Transaction:", disburseTx.hash);

  const borrowerBalanceAfter = await hre.ethers.provider.getBalance(borrower.address);
  console.log("Borrower balance after:", hre.ethers.formatEther(borrowerBalanceAfter), "MNT");

  const loanAfterDisbursement = await eduLoan.getLoanDetails(loanId);
  console.log("  Status:", getLoanStatusName(loanAfterDisbursement.status));
  console.log("  Disbursement Time:", new Date(Number(loanAfterDisbursement.disbursementTime) * 1000).toLocaleString());
  console.log("  Next Payment Due:", new Date(Number(loanAfterDisbursement.nextPaymentDue) * 1000).toLocaleString());
  console.log("");

  // ========== SCENARIO 4: Borrower Pays First Installment ==========
  console.log("📋 SCENARIO 4: Borrower Pays First Installment");
  console.log("-".repeat(60));

  const installmentAmount = loanAfterDisbursement.installmentAmount;
  console.log("Paying installment:", hre.ethers.formatEther(installmentAmount), "MNT");

  const payTx = await eduLoan.connect(borrower).payInstallment(loanId, {
    value: installmentAmount
  });
  await payTx.wait();
  console.log("✅ Installment paid! Transaction:", payTx.hash);

  const loanAfterPayment = await eduLoan.getLoanDetails(loanId);
  console.log("  Status:", getLoanStatusName(loanAfterPayment.status));
  console.log("  Installments Paid:", loanAfterPayment.installmentsPaid.toString(), "/", duration);
  console.log("  Amount Paid:", hre.ethers.formatEther(loanAfterPayment.paidAmount), "MNT");

  const remaining = await eduLoan.getRemainingAmount(loanId);
  console.log("  Remaining:", hre.ethers.formatEther(remaining), "MNT");
  console.log("");

  // ========== SCENARIO 5: Check Payment Status ==========
  console.log("📋 SCENARIO 5: Check Payment Status");
  console.log("-".repeat(60));

  const isLate = await eduLoan.isPaymentLate(loanId);
  console.log("Is payment late?", isLate);

  const penalty = await eduLoan.getLatePenalty(loanId);
  console.log("Late penalty:", hre.ethers.formatEther(penalty), "MNT");
  console.log("");

  // ========== SUMMARY ==========
  console.log("=".repeat(60));
  console.log("📊 SUMMARY");
  console.log("=".repeat(60));

  const finalContractBalance = await eduLoan.contractBalance();
  console.log("Contract Balance:", hre.ethers.formatEther(finalContractBalance), "MNT");

  const allLoanIds = await eduLoan.getAllLoanIds();
  console.log("Total Loans Created:", allLoanIds.length);

  const borrowerLoans = await eduLoan.getBorrowerLoans(borrower.address);
  console.log("Borrower's Loans:", borrowerLoans.length);

  console.log("\n✨ Interaction complete!");
  console.log("=".repeat(60) + "\n");

  // Display loan details
  console.log("📄 Full Loan Details:");
  console.log("-".repeat(60));
  displayLoanDetails(loanAfterPayment);
}

function getLoanStatusName(status) {
  const statuses = [
    "Pending",
    "Approved",
    "Disbursed",
    "Repaying",
    "Completed",
    "Rejected",
    "Defaulted"
  ];
  return statuses[status] || "Unknown";
}

function displayLoanDetails(loan) {
  console.log("Loan ID:", loan.loanId.toString());
  console.log("Borrower:", loan.borrower);
  console.log("Amount:", hre.ethers.formatEther(loan.amount), "MNT");
  console.log("Interest Rate:", Number(loan.interestRate) / 100, "%");
  console.log("Duration:", loan.duration.toString(), "months");
  console.log("Installment Amount:", hre.ethers.formatEther(loan.installmentAmount), "MNT");
  console.log("Total Repayable:", hre.ethers.formatEther(loan.totalRepayable), "MNT");
  console.log("Paid Amount:", hre.ethers.formatEther(loan.paidAmount), "MNT");
  console.log("Installments Paid:", loan.installmentsPaid.toString());
  console.log("Status:", getLoanStatusName(loan.status));
  console.log("Purpose:", loan.purpose);

  if (Number(loan.disbursementTime) > 0) {
    console.log("Disbursement Time:", new Date(Number(loan.disbursementTime) * 1000).toLocaleString());
    console.log("Next Payment Due:", new Date(Number(loan.nextPaymentDue) * 1000).toLocaleString());
  }
  console.log("-".repeat(60));
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
