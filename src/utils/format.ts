import {
  EXPENSE_CATEGORIES,
  type Expense,
  type ExpenseCategory,
  type Invoice,
  type InvoiceItem,
  type JobCosting,
  type MaterialLine,
  type MonthlyPnLSummary,
  type Payment,
  type PaymentStatus,
} from '../types';

export const BLUEPRINT_LIMITS = {
  idPattern: /^[a-zA-Z0-9_-]+$/,
  datePattern: /^[0-9]{4}-[0-9]{2}-[0-9]{2}$/,
  pincodePattern: /^[0-9]{6}$/,
  maxItems: 30,
  maxName: 120,
  maxPhone: 20,
  maxAddress: 300,
  maxNotes: 500,
  maxTitle: 160,
  maxDescription: 250,
  maxInvoiceNumber: 40,
  maxPrefix: 15,
  maxReference: 120,
};

export function todayISO(): string {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function currentMonthISO(): string {
  return todayISO().slice(0, 7);
}

export function formatCurrency(amount: number, symbol = '₹'): string {
  const safe = Number.isFinite(amount) ? amount : 0;
  const absFormatted = new Intl.NumberFormat('en-IN', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(Math.abs(safe));
  return `${safe < 0 ? '-' : ''}${symbol}${absFormatted}`;
}

export function formatCurrencyCompact(amount: number, symbol = '₹'): string {
  const safe = Number.isFinite(amount) ? amount : 0;
  const absFormatted = new Intl.NumberFormat('en-IN', {
    minimumFractionDigits: 0,
    maximumFractionDigits: 0,
  }).format(Math.round(Math.abs(safe)));
  return `${safe < 0 ? '-' : ''}${symbol}${absFormatted}`;
}

export function formatPDFMoney(amount: number, code = 'Rs.'): string {
  const safe = Number.isFinite(amount) ? amount : 0;
  const absFormatted = new Intl.NumberFormat('en-IN', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(Math.abs(safe));
  return `${safe < 0 ? '-' : ''}${code} ${absFormatted}`;
}

export function formatDisplayDate(dateStr: string): string {
  if (!dateStr || !BLUEPRINT_LIMITS.datePattern.test(dateStr)) return dateStr || '-';
  const [y, m, d] = dateStr.split('-').map(Number);
  const dt = new Date(y, m - 1, d);
  return dt.toLocaleDateString('en-IN', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });
}

export function formatMonthLabel(monthStr: string): string {
  if (!monthStr || !/^[0-9]{4}-[0-9]{2}$/.test(monthStr)) return monthStr || 'All Months';
  const [y, m] = monthStr.split('-').map(Number);
  const dt = new Date(y, m - 1, 1);
  return dt.toLocaleDateString('en-IN', { month: 'long', year: 'numeric' });
}

export function isDateInFilter(
  dateStr: string,
  monthFilter: string,
  fromDate: string,
  toDate: string
): boolean {
  if (!dateStr) return false;
  if (monthFilter && monthFilter !== 'all' && !dateStr.startsWith(monthFilter)) {
    return false;
  }
  if (fromDate && dateStr < fromDate) return false;
  if (toDate && dateStr > toDate) return false;
  return true;
}

export function toMinorUnits(n: number): number {
  const num = Number(n);
  if (!Number.isFinite(num) || num === 0) return 0;
  return Math.sign(num) * Math.round((Math.abs(num) + 1e-9) * 100);
}

export function fromMinorUnits(minor: number): number {
  if (!Number.isFinite(minor) || minor === 0) return 0;
  return Math.round(minor) / 100;
}

export function round2(n: number): number {
  return fromMinorUnits(toMinorUnits(n));
}

export function sumMoney(values: number[]): number {
  let totalMinor = 0;
  for (const v of values) {
    totalMinor += toMinorUnits(v);
  }
  return fromMinorUnits(totalMinor);
}

export function sanitizeText(value: string, maxLen: number): string {
  return (value || '').trim().slice(0, maxLen);
}

export function isInvoiceActive(inv: Pick<Invoice, 'status'>): boolean {
  return inv.status !== 'voided';
}

export function calculateInvoiceTotals(
  items: InvoiceItem[],
  discountInput: number,
  paidAmountInput: number,
  labourChargesInput = 0,
  transportChargesInput = 0
): {
  items: InvoiceItem[];
  subtotal: number;
  discount: number;
  labourCharges: number;
  transportCharges: number;
  total: number;
  paidAmount: number;
  balanceDue: number;
  paymentStatus: PaymentStatus;
} {
  let subtotalMinor = 0;
  const cleanItems = items.map((item, idx) => {
    const rawSqFeet = Number(item.sqFeet ?? item.quantity ?? 0);
    const sqFeet = Math.max(0.01, round2(Number.isFinite(rawSqFeet) ? rawSqFeet : 0));
    const rawUnitPrice = Number(item.unitPrice);
    const unitPriceMinor = Math.max(0, toMinorUnits(Number.isFinite(rawUnitPrice) ? rawUnitPrice : 0));
    const unitPrice = fromMinorUnits(unitPriceMinor);
    const lineTotalMinor = Math.round((toMinorUnits(sqFeet) * unitPriceMinor) / 100);
    subtotalMinor += lineTotalMinor;
    return {
      id: item.id,
      order: idx,
      description: sanitizeText(item.description, 200) || 'Material',
      sqFeet,
      unit: sanitizeText(item.unit || 'sq ft', 20) || 'sq ft',
      unitPrice,
      lineTotal: fromMinorUnits(lineTotalMinor),
    };
  });

  const subtotal = fromMinorUnits(subtotalMinor);
  const discountMinor = Math.min(subtotalMinor, Math.max(0, toMinorUnits(discountInput)));
  const labourMinor = Math.max(0, toMinorUnits(labourChargesInput));
  const transportMinor = Math.max(0, toMinorUnits(transportChargesInput));
  const totalMinor = Math.max(0, subtotalMinor - discountMinor + labourMinor + transportMinor);
  const paidMinor = Math.max(0, toMinorUnits(paidAmountInput));
  const balanceMinor = Math.max(0, totalMinor - paidMinor);

  const discount = fromMinorUnits(discountMinor);
  const labourCharges = fromMinorUnits(labourMinor);
  const transportCharges = fromMinorUnits(transportMinor);
  const total = fromMinorUnits(totalMinor);
  const paidAmount = fromMinorUnits(paidMinor);
  const balanceDue = fromMinorUnits(balanceMinor);

  let paymentStatus: PaymentStatus = 'unpaid';
  if (totalMinor === 0 || balanceMinor === 0) {
    paymentStatus = 'paid';
  } else if (paidMinor > 0) {
    paymentStatus = 'partial';
  }

  return {
    items: cleanItems,
    subtotal,
    discount,
    labourCharges,
    transportCharges,
    total,
    paidAmount,
    balanceDue,
    paymentStatus,
  };
}

export function calculateJobCostingTotals(
  materials: MaterialLine[],
  labourCost: number,
  transportCost: number,
  installationCost: number,
  otherJobCost: number,
  estimatedSellingPrice: number
) {
  let totalMaterialMinor = 0;
  const cleanMaterials = materials.slice(0, BLUEPRINT_LIMITS.maxItems).map((m) => {
    const qty = Math.max(0.01, round2(Number.isFinite(Number(m.quantity)) ? Number(m.quantity) : 0));
    const unitCostMinor = Math.max(0, toMinorUnits(Number.isFinite(Number(m.unitCost)) ? Number(m.unitCost) : 0));
    const totalCostMinor = Math.round((toMinorUnits(qty) * unitCostMinor) / 100);
    totalMaterialMinor += totalCostMinor;
    return {
      category: m.category,
      name: sanitizeText(m.name, 120) || 'Material',
      quantity: qty,
      unit: sanitizeText(m.unit, 20) || 'nos',
      unitCost: fromMinorUnits(unitCostMinor),
      totalCost: fromMinorUnits(totalCostMinor),
    };
  });

  const labourMinor = Math.max(0, toMinorUnits(labourCost));
  const transportMinor = Math.max(0, toMinorUnits(transportCost));
  const installationMinor = Math.max(0, toMinorUnits(installationCost));
  const otherMinor = Math.max(0, toMinorUnits(otherJobCost));
  const totalJobMinor =
    totalMaterialMinor + labourMinor + transportMinor + installationMinor + otherMinor;
  const sellingMinor = Math.max(0, toMinorUnits(estimatedSellingPrice));
  const estimatedProfitMinor = sellingMinor - totalJobMinor;

  return {
    materials: cleanMaterials,
    totalMaterialCost: fromMinorUnits(totalMaterialMinor),
    labourCost: fromMinorUnits(labourMinor),
    transportCost: fromMinorUnits(transportMinor),
    installationCost: fromMinorUnits(installationMinor),
    otherJobCost: fromMinorUnits(otherMinor),
    totalJobCost: fromMinorUnits(totalJobMinor),
    estimatedSellingPrice: fromMinorUnits(sellingMinor),
    estimatedProfit: fromMinorUnits(estimatedProfitMinor),
  };
}

export function computeMonthlyPnL(
  month: string,
  invoices: Invoice[],
  payments: Payment[],
  jobCostings: JobCosting[],
  expenses: Expense[]
): MonthlyPnLSummary {
  const activeInvoices = invoices.filter(isInvoiceActive);
  const voidedInvoiceIds = new Set(
    invoices.filter((inv) => !isInvoiceActive(inv)).map((inv) => inv.id)
  );
  const activePayments = payments.filter((p) => !voidedInvoiceIds.has(p.invoiceId));

  const monthInvoices = activeInvoices.filter((inv) => inv.date.startsWith(month));
  const monthPayments = activePayments.filter((p) => p.date.startsWith(month));
  const monthJobs = jobCostings.filter((j) => j.date.startsWith(month));
  const monthExpenses = expenses.filter((e) => e.date.startsWith(month));

  const invoicedSales = sumMoney(monthInvoices.map((inv) => inv.total));
  const totalDiscounts = sumMoney(monthInvoices.map((inv) => inv.discount));
  const monthPendingReceivables = sumMoney(monthInvoices.map((inv) => inv.balanceDue));
  const totalOutstandingReceivables = sumMoney(activeInvoices.map((inv) => inv.balanceDue));

  const cashCollected = sumMoney(monthPayments.map((p) => p.amount));
  const advanceCollected = sumMoney(
    monthPayments.filter((p) => p.isAdvance).map((p) => p.amount)
  );
  const balanceCollected = sumMoney(
    monthPayments.filter((p) => !p.isAdvance).map((p) => p.amount)
  );

  const materialCosts = sumMoney(monthJobs.map((j) => j.totalMaterialCost));
  const labourCosts = sumMoney(monthJobs.map((j) => j.labourCost));
  const jobTransportCosts = sumMoney(monthJobs.map((j) => j.transportCost));
  const installationCosts = sumMoney(monthJobs.map((j) => j.installationCost));
  const otherJobCosts = sumMoney(monthJobs.map((j) => j.otherJobCost));
  const totalDirectJobCosts = sumMoney([
    materialCosts,
    labourCosts,
    jobTransportCosts,
    installationCosts,
    otherJobCosts,
  ]);

  const operatingExpensesByCategoryMinor = EXPENSE_CATEGORIES.reduce((acc, cat) => {
    acc[cat] = 0;
    return acc;
  }, {} as Record<ExpenseCategory, number>);

  for (const exp of monthExpenses) {
    operatingExpensesByCategoryMinor[exp.category] =
      (operatingExpensesByCategoryMinor[exp.category] || 0) + toMinorUnits(exp.amount);
  }

  const operatingExpensesByCategory = EXPENSE_CATEGORIES.reduce((acc, cat) => {
    acc[cat] = fromMinorUnits(operatingExpensesByCategoryMinor[cat] || 0);
    return acc;
  }, {} as Record<ExpenseCategory, number>);

  const totalOperatingExpenses = sumMoney(monthExpenses.map((e) => e.amount));

  const grossProfit = fromMinorUnits(toMinorUnits(invoicedSales) - toMinorUnits(totalDirectJobCosts));
  const totalAllCosts = sumMoney([totalDirectJobCosts, totalOperatingExpenses]);
  const netProfitAccrual = fromMinorUnits(
    toMinorUnits(invoicedSales) - toMinorUnits(totalAllCosts)
  );
  const netProfitMarginPct =
    invoicedSales > 0 ? round2((netProfitAccrual / invoicedSales) * 100) : 0;
  const netCashFlow = fromMinorUnits(toMinorUnits(cashCollected) - toMinorUnits(totalAllCosts));

  return {
    month,
    invoicedSales,
    invoicedCount: monthInvoices.length,
    totalDiscounts,
    cashCollected,
    advanceCollected,
    balanceCollected,
    paymentCount: monthPayments.length,
    monthPendingReceivables,
    totalOutstandingReceivables,
    materialCosts,
    labourCosts,
    jobTransportCosts,
    installationCosts,
    otherJobCosts,
    totalDirectJobCosts,
    grossProfit,
    operatingExpensesByCategory,
    totalOperatingExpenses,
    totalAllCosts,
    netProfitAccrual,
    netProfitMarginPct,
    netCashFlow,
  };
}

export function generateInvoiceNumber(prefix: string, seq: number, dateStr?: string): string {
  const cleanPrefix = (prefix || 'NZ').replace(/[^a-zA-Z0-9-]/g, '').toUpperCase() || 'NZ';
  const year =
    dateStr && /^[0-9]{4}/.test(dateStr) ? dateStr.slice(0, 4) : String(new Date().getFullYear());
  return `${cleanPrefix}-INV-${year}-${String(seq).padStart(3, '0')}`;
}
