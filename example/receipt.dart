import 'package:escpos_receipt/escpos_receipt.dart';

/// The sample receipt: a Cairo cafe that prints in Arabic and English.
ReceiptBuilder sampleReceipt() {
  final receipt = ReceiptBuilder(
    paper: PaperWidth.mm80,
    codePage: CodePage.cp1256,
    arabicMode: ArabicMode.raw,
  )
    ..centre('كافيه النخيل', bold: true, heightScale: 2)
    ..centre('CAFE EL NAKHEEL')
    ..centre('12 شارع الجيش، طنطا')
    ..divider()
    ..row('لاتيه كبير', '25.00')
    ..row('كرواسون بالشوكولاتة', '18.00')
    ..row('مياه', '5.00')
    ..divider()
    ..row('الإجمالي', '48.00', bold: true)
    ..row('ض.ق.م 14%', '6.72')
    ..row('المدفوع', '54.72', bold: true)
    ..divider()
    ..line('فاتورة ضريبية', align: Align.centre)
    ..qr('https://cafe.example/receipt/1042')
    ..centre('شكراً لزيارتكم')
    ..feed(2)
    ..cut();
  return receipt;
}

void main() {
  final bytes = sampleReceipt().build();
  print('${bytes.length} bytes for one receipt');
}
