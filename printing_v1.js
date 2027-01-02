(() => {
  const client = window.__masna3iClient || window.supabase?.createClient?.(
    'https://cdocbsrotkkhexmnpkqe.supabase.co',
    'sb_publishable_ocu_lJDJPVuF3Lh3yVXY3g_0_T8PD1y'
  );
  if (!client) return;
  window.__masna3iClient = client;
  const esc = (v) => String(v ?? '').replace(/[&<>'"]/g, (c) => ({ '&':'&amp;','<':'&lt;','>':'&gt;',"'":'&#039;','"':'&quot;' }[c]));
  const money = (v) => new Intl.NumberFormat('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(Number(v || 0)) + ' ج';
  const minus = (v) => '<bdi dir="ltr">−' + money(Math.abs(Number(v || 0))) + '</bdi>';
  const piecesLabel = (n) => (n === 1 ? 'قطعة' : n === 2 ? 'قطعتين' : n >= 3 && n <= 10 ? 'قطع' : 'قطعة');

  // صفوف الإجماليات بترتيب واحد للورق والشاشة: الإجمالي ← مرتجع ← خصم ← الصافي ← المدفوع ← المتبقي
  // بلوك الفاتورة: يخص الفاتورة دي لوحدها
  function invoiceRows(t) {
    const rows = [{ label: 'الإجمالي', value: money(t.gross) }];
    if (t.returnCredit > 0) rows.push({ label: 'مرتجع (' + String(t.returnPieces) + ' ' + piecesLabel(t.returnPieces) + ')', value: minus(t.returnCredit), cls: 'deduct' });
    if (t.discountAmount > 0) rows.push({ label: 'خصم على الفاتورة', value: minus(t.discountAmount), cls: 'deduct' });
    rows.push({ label: 'الصافي', value: money(t.net), cls: 'strong' });
    return rows;
  }

  // بلوك حساب العميل: كل سطر بيقول مين عليه، والسلسلة بتجمع من فوق لتحت
  function accountRows(t) {
    const net = Number(t.accountNet || 0); // موجب = عليه، سالب = ليه
    const owedTotal = Number(t.accountBilled || 0);
    const prev = Number(t.previousBalance || 0);
    const rows = [
      { label: 'العميل عليه بدون الفاتورة دي', value: money(prev) },
      { label: 'الفاتورة دي' + ((t.returnCredit > 0 || t.discountAmount > 0) ? ' (بعد المرتجع/الخصم)' : ''), value: money(t.net) },
      { label: 'إجمالي اللي عليه', value: money(owedTotal), cls: 'strong' },
      { label: 'العميل دفع', value: money(t.accountCollected) },
    ];
    return rows;
  }

  // الجملة الأخيرة بكلام عادي: مين ليه ومين عليه
  function balanceSentence(t) {
    const net = Number(t.accountNet || 0);
    const amount = money(Math.abs(net));
    if (Math.abs(net) < 0.005) return 'الحساب مسدد بالكامل — مفيش باقي';
    if (net < 0) return 'الباقي ' + amount + ' ليه عندك';
    return 'الباقي ' + amount + ' عليه';
  }

  const rowsHtml = (rows) => rows.map((r) => '<p' + (r.cls ? ' class="' + r.cls + '"' : '') + '><span>' + esc(r.label) + '</span><b>' + r.value + '</b></p>').join('');

  async function printInvoice(id) {
    const { data: inv, error: invError } = await client.from('invoices').select('id,sale_id,invoice_number,invoice_date,agreed_total').eq('id', id).single();
    if (invError) throw invError;
    if (!inv) throw new Error('الفاتورة غير موجودة');
    const [b, l, s, m, c] = await Promise.all([
      client.from('v_invoice_balances').select('*').eq('invoice_id', id).single(),
      client.from('invoice_lines').select('model_id,quantity,unit_price,line_total,agreed_line_total').eq('invoice_id', id),
      client.from('sales').select('customer_id,external_customer_name,notes').eq('id', inv.sale_id).single(),
      client.from('models').select('id,code,name'),
      client.from('customers').select('id,name,phone'),
    ]);
    if (b.error) throw b.error; if (l.error) throw l.error; if (s.error) throw s.error;
    const bal = b.data, sale = s.data, models = m.data || [], customers = c.data || [];
    const customer = sale?.external_customer_name || customers.find((x) => x.id === sale?.customer_id)?.name || 'عميل غير محدد';
    const kind = bal.sale_kind === 'clearance_sale' ? 'بيع تصفية / خصم' : bal.sale_kind === 'return_redelivery' ? 'إعادة تسليم مرتجع' : 'بيع عادي';
    const hasAgreed = (l.data || []).some((x) => x.agreed_line_total != null) || inv.agreed_total != null;
    const lineRows = (l.data || []).map((x, i) => {
      const md = models.find((z) => z.id === x.model_id);
      const lineAmt = hasAgreed && x.agreed_line_total != null ? '<b>' + money(x.agreed_line_total) + '</b>' : money(x.line_total);
      return '<tr><td>' + String(i + 1) + '</td><td>' + esc(md?.code) + ' — ' + esc(md?.name) + '</td><td>' + String(x.quantity) + '</td><td>' + money(x.unit_price) + '</td><td>' + lineAmt + '</td></tr>';
    }).join('');
    const agreedBlock = inv.agreed_total != null
      ? '<section class="invoice-total" style="margin-top:14px"><p><b>الإجمالي المتفق عليه:</b> <b>' + money(inv.agreed_total) + '</b></p><p>موزع على البنود بنسبة التكلفة الأصلية لكل بند.</p></section>'
      : '';

    // المرتجعات والخصومات: مستندان منفصلان، كل واحد بقيمته وباسمه
    let returnDocs = [], discounts = [];
    try {
      const rets = await client.from('returns').select('id,return_number,return_date,notes').eq('sale_id', inv.sale_id).order('return_date');
      returnDocs = rets.data || [];
      if (returnDocs.length) {
        const rl = await client.from('return_lines').select('return_id,quantity,financial_credit_amount').in('return_id', returnDocs.map((d) => d.id));
        const byDoc = new Map();
        (rl.data || []).forEach((row) => {
          const acc = byDoc.get(row.return_id) || { pieces: 0, credit: 0 };
          acc.pieces += Number(row.quantity || 0);
          acc.credit += Number(row.financial_credit_amount || 0);
          byDoc.set(row.return_id, acc);
        });
        returnDocs = returnDocs.map((d) => ({ ...d, pieces: byDoc.get(d.id)?.pieces || 0, credit: byDoc.get(d.id)?.credit || 0 }));
      }
    } catch (e) { /* العرض الأساسي يكمل حتى لو تعذر جلب المرتجعات */ }
    try {
      const ds = await client.from('sale_discounts').select('id,document_number,discount_date,amount,reason').eq('sale_id', inv.sale_id).order('discount_date');
      discounts = (ds.data || []).map((d) => ({ ...d, amount: Number(d.amount || 0) }));
    } catch (e) { /* العرض الأساسي يكمل حتى لو تعذر جلب الخصومات */ }

    // مستندات العكس (الخصم والمرتجع) — بتظهر كسطر منفصل، والأصل بيفضل زي ما هو
    let discountReversals = [], returnReversals = [];
    try {
      if (discounts.length) {
        const dr = await client.from('sale_discount_reversals').select('id,document_number,reversal_date,amount,reason,discount_id').in('discount_id', discounts.map((d) => d.id));
        discountReversals = dr.data || [];
      }
    } catch (e) { /* العرض يكمل */ }
    try {
      if (returnDocs.length) {
        const rr = await client.from('sale_return_reversals').select('id,document_number,reversal_date,amount,reason,return_id').in('return_id', returnDocs.map((d) => d.id));
        returnReversals = rr.data || [];
      }
    } catch (e) { /* العرض يكمل */ }
    const discountReversed = new Set(discountReversals.map((r) => r.discount_id));
    const returnReversed = new Set(returnReversals.map((r) => r.return_id));

    // حساب العميل: كله من مصدر واحد (رصيد العميل الحالي)، والسلسلة بتجمع من فوق لتحت
    let accountBilled = 0, accountCollected = 0, accountDue = 0, accountCredit = 0, accountNet = 0;
    if (sale?.customer_id) {
      try {
        const cb = await client.from('v_customer_account_balances')
          .select('billed_sales,net_balance,amount_due,customer_credit,collected')
          .eq('customer_id', sale.customer_id).limit(1);
        const bal2 = (cb.data || [])[0];
        if (bal2) {
          accountBilled = Number(bal2.billed_sales || 0);
          accountCollected = Number(bal2.collected || 0);
          accountDue = Number(bal2.amount_due || 0);
          accountCredit = Number(bal2.customer_credit || 0);
          accountNet = Number(bal2.net_balance || 0);
        }
      } catch (e) { /* الفاتورة تطبع حتى لو تعذر جلب حساب العميل */ }
    }

    const t = {
      gross: Number(bal.invoice_total || 0),
      returnPieces: returnDocs.reduce((s2, d) => s2 + Number(d.pieces || 0), 0),
      returnCredit: returnDocs.reduce((s2, d) => s2 + Number(d.credit || 0), 0),
      discountAmount: discounts.reduce((s2, d) => s2 + Number(d.amount || 0), 0),
      accountBilled,
      accountCollected,
      accountDue,
      accountCredit,
      accountNet,
    };
    t.net = Math.max(t.gross - t.returnCredit - t.discountAmount, 0);
    // «عليه بدون الفاتورة دي» = إجمالي اللي عليه الآن − صافي الفاتورة دي.
    // (مش «قبل الفاتورة» — الفاتورة ممكن تكون بتاريخ أقدم من فواتير تانية، فالوصف لازم يبقى صحيح في أي حالة.)
    t.previousBalance = Math.round((accountBilled - t.net) * 100) / 100;
    const rows = invoiceRows(t);
    const accRows = accountRows(t);
    const balanceLine = balanceSentence(t);

    const returnBlock = returnDocs.length
      ? '<section class="invoice-total" style="margin-top:14px"><p><b>مرتجعات على هذه الفاتورة</b></p></section><table><thead><tr><th>رقم المستند</th><th>التاريخ</th><th>القطع</th><th>القيمة</th><th>السبب</th></tr></thead><tbody>'
        + returnDocs.map((d) => '<tr><td><b>' + esc(d.return_number) + '</b> ' + (returnReversed.has(d.id) ? '<small class="rev-flag">(معكوس)</small>' : '<button type="button" class="inv-rev" data-rev-return="' + esc(d.id) + '">عكس</button>') + '</td><td>' + esc(d.return_date || '—') + '</td><td>' + String(d.pieces) + '</td><td>' + money(d.credit) + '</td><td>' + esc(d.notes || '—') + '</td></tr>').join('')
        + '</tbody></table>'
      : '';
    const discountBlock = discounts.length
      ? '<section class="invoice-total" style="margin-top:14px"><p><b>خصومات على هذه الفاتورة</b></p></section><table><thead><tr><th>رقم المستند</th><th>التاريخ</th><th>القيمة</th><th>السبب</th></tr></thead><tbody>'
        + discounts.map((d) => '<tr><td><b>' + esc(d.document_number) + '</b> ' + (discountReversed.has(d.id) ? '<small class="rev-flag">(معكوس)</small>' : '<button type="button" class="inv-rev" data-rev-discount="' + esc(d.id) + '">عكس</button>') + '</td><td>' + esc(d.discount_date || '—') + '</td><td>' + money(d.amount) + '</td><td>' + esc(d.reason || '—') + '</td></tr>').join('')
        + '</tbody></table>'
      : '';


    // ===== هوية الفاتورة: المصنع من الإعدادات، وخيوط بلوك ثابت في الكود =====
    const CHIOUT = { name: 'خيوط', phone: '+20 102 844 0402', whatsapp: '201153969767', mark: './chiout-mark.svg', wordmark: './chiout-wordmark.svg', qr: './chiout-qr.png' };
    const factory = window.__masna3iFactory || {};
    const facName = factory.name || 'المصنع';
    const facPhones = (Array.isArray(factory.phones) ? factory.phones : []).filter(Boolean);
    const facAddress = factory.address || '';
    const facWa = String(factory.whatsapp || '').replace(/[^0-9]/g, '');
    const makeQr = async (text, width) => {
      try {
        if (!text || !window.QRCode || typeof window.QRCode.toDataURL !== 'function') return '';
        return await window.QRCode.toDataURL(text, { width, margin: 1, errorCorrectionLevel: 'M' });
      } catch (_) { return ''; }
    };
    const uploadedQr = factory.whatsapp_qr_data_url || '';
    const bigQr = uploadedQr || (facWa ? await makeQr('https://wa.me/' + facWa, 520) : '');
    const chioutWa = String(CHIOUT.whatsapp || '').replace(/[^0-9]/g, '');
    const smallQr = CHIOUT.qr || (chioutWa ? await makeQr('https://wa.me/' + chioutWa, 180) : '');
    const factoryBlock = '<div class="inv-factory">'
      + (factory.logo_data_url ? '<img class="inv-logo" src="' + esc(factory.logo_data_url) + '" alt="' + esc(facName) + '" />' : '')
      + '<div class="inv-factory-text"><b class="inv-factory-name">' + esc(facName) + '</b>'
      + facPhones.map((ph) => '<span dir="ltr">' + esc(ph) + '</span>').join('')
      + (facAddress ? '<small>' + esc(facAddress) + '</small>' : '')
      + '</div></div>';
    // أساس الفاتورة الإلكترونية: بيتطبع بس لما يكون فيه قيمة فعلية — الفواتير الحالية زي ما هي.
    const taxReg = String(factory.tax_registration_number || '').trim();
    const etaQr = factory.eta_qr_data_url || '';
    const taxBlock = (taxReg || etaQr)
      ? '<div class="inv-tax">'
        + (taxReg ? '<span>رقم التسجيل الضريبي: <b>' + esc(taxReg) + '</b></span>' : '')
        + (etaQr ? '<img src="' + esc(etaQr) + '" alt="ETA QR" />' : '')
        + '</div>'
      : '';
    const chioutBlock = '<aside class="inv-chiout">'
      + '<div class="inv-chiout-brand">'
      + (CHIOUT.mark ? '<img class="inv-chiout-mark" src="' + CHIOUT.mark + '" alt="" onerror="this.style.display=\'none\'" />' : '')
      + (CHIOUT.wordmark ? '<img class="inv-chiout-word" src="' + CHIOUT.wordmark + '" alt="' + esc(CHIOUT.name) + '" onerror="this.style.display=\'none\'" />' : '<b>' + esc(CHIOUT.name) + '</b>')
      + '</div>'
      + (CHIOUT.phone ? '<span dir="ltr">' + esc(CHIOUT.phone) + '</span>' : '')
      + (smallQr ? '<img class="inv-chiout-qr" src="' + smallQr + '" alt="' + esc(CHIOUT.name) + ' واتساب" onerror="this.style.display=\'none\'" />' : '')
      + '</aside>';
    // كود الواتساب بقى جوه صف البيانات العلوي (مع العنوان) بدل شريط كامل في النص
    const waBlock = bigQr
      ? '<div class="inv-wa inv-wa-inline"><img src="' + bigQr + '" alt="واتساب المصنع" /><span>امسح الكود وتواصل معانا واتساب</span></div>'
      : '<div class="inv-wa inv-wa-inline"><div class="inv-wa-placeholder">كود واتساب المصنع</div><span>امسح الكود وتواصل معانا واتساب</span></div>';
    const pageFooter = '<div class="invoice-print-repeat">' + esc(facName) + ' — فاتورة بيع رقم ' + esc(inv.invoice_number) + ' — ' + esc(inv.invoice_date) + '</div>';
    const a4 = pageFooter + '<article class="invoice-sheet a4" dir="rtl"><header class="inv-head">' + factoryBlock + '<div class="inv-title"><h1>فاتورة بيع</h1><p>رقم: <b>' + esc(inv.invoice_number) + '</b></p><p>التاريخ: ' + esc(inv.invoice_date) + '</p><p>النوع: ' + kind + '</p>' + waBlock + '</div>' + chioutBlock + '</header>' + taxBlock
      + '<section class="invoice-info"><div><small>العميل</small><b>' + esc(customer) + '</b></div><div><small>الإجمالي</small><b>' + money(t.gross) + '</b></div></section>'
      + '<table class="inv-lines"><thead><tr><th>#</th><th>الموديل</th><th>الكمية</th><th>سعر القطعة</th><th>الإجمالي</th></tr></thead><tbody>' + lineRows + '</tbody></table>'
      + agreedBlock
      + '<div class="inv-bottom">'
      + '<section class="invoice-total inv-details"><p class="inv-block-title">تفاصيل الفاتورة</p>' + rowsHtml(rows) + '</section>'
      + (sale?.customer_id ? '<section class="invoice-total inv-account"><p class="inv-block-title">حساب العميل</p>' + rowsHtml(accRows) + '<p class="inv-balance">' + esc(balanceLine) + '</p></section>' : '')
      + '</div>'
      + returnBlock + (returnReversals.length ? '<table style="margin-top:10px"><thead><tr><th>عكس مرتجع</th><th>التاريخ</th><th>القيمة</th><th>السبب</th></tr></thead><tbody>' + returnReversals.map((r) => '<tr><td><b>' + esc(r.document_number) + '</b></td><td>' + esc(r.reversal_date || '—') + '</td><td>' + money(r.amount) + '</td><td>' + esc(r.reason || '—') + '</td></tr>').join('') + '</tbody></table>' : '')
      + discountBlock + (discountReversals.length ? '<table style="margin-top:10px"><thead><tr><th>عكس خصم</th><th>التاريخ</th><th>القيمة</th><th>السبب</th></tr></thead><tbody>' + discountReversals.map((r) => '<tr><td><b>' + esc(r.document_number) + '</b></td><td>' + esc(r.reversal_date || '—') + '</td><td>' + money(r.amount) + '</td><td>' + esc(r.reason || '—') + '</td></tr>').join('') + '</tbody></table>' : '')
      + (sale?.notes ? '<div class="invoice-note"><b>ملاحظات:</b> ' + esc(sale.notes) + '</div>' : '')
      + '<footer><span class="inv-pages"></span> مصنعي — إعادة الطباعة لا تنشئ حركة جديدة. المرتجع والخصم وإلغاء الفاتورة مستندات منفصلة. بلوك «الفاتورة» يخص الفاتورة دي لوحدها، وبلوك «حساب العميل» بيجمّع من فوق لتحت: اللي عليه بدون الفاتورة دي + الفاتورة دي = إجمالي اللي عليه، ناقص اللي دفعه = الباقي.</footer></article>';

    const thermalRows = '<table class="th-lines"><thead><tr><th>الصنف</th><th>كمية</th><th>قيمة</th></tr></thead><tbody>'
      + (l.data || []).map((x) => {
        const md = models.find((z) => z.id === x.model_id);
        const amt = hasAgreed && x.agreed_line_total != null ? x.agreed_line_total : x.line_total;
        return '<tr><td>' + esc(md?.code || '—') + '</td><td>' + String(x.quantity) + '</td><td>' + money(amt) + '</td></tr>';
      }).join('') + '</tbody></table>';
    const thermal = '<article class="invoice-sheet thermal" dir="rtl"><header class="th-head">'
      + (factory.logo_data_url ? '<img class="inv-logo th-logo" src="' + esc(factory.logo_data_url) + '" alt="' + esc(facName) + '" />' : '')
      + '<b>' + esc(facName) + '</b>' + facPhones.slice(0, 2).map((ph) => '<small dir="ltr">' + esc(ph) + '</small>').join('') + '</header>'
      + (bigQr ? '<div class="th-wa"><img src="' + bigQr + '" alt="واتساب المصنع" /><span>واتساب</span></div>' : '')
      + '<div class="th-chiout">'
        + '<div class="th-chiout-brand">'
        + (CHIOUT.mark ? '<img class="th-chiout-mark" src="' + CHIOUT.mark + '" alt="" onerror="this.style.display=\'none\'" />' : '')
        + (CHIOUT.wordmark ? '<img class="th-chiout-word" src="' + CHIOUT.wordmark + '" alt="' + esc(CHIOUT.name) + '" onerror="this.style.display=\'none\'" />' : '<b>' + esc(CHIOUT.name) + '</b>')
        + '</div>'
        + (CHIOUT.phone ? '<span dir="ltr">' + esc(CHIOUT.phone) + '</span>' : '')
        + (smallQr ? '<img class="th-chiout-qr" src="' + smallQr + '" alt="' + esc(CHIOUT.name) + ' واتساب" onerror="this.style.display=\'none\'" />' : '')
      + '</div>'
      + '<div class="th-meta"><p>فاتورة بيع رقم <b>' + esc(inv.invoice_number) + '</b></p><p>التاريخ: ' + esc(inv.invoice_date) + '</p><p>العميل: ' + esc(customer) + '</p></div>'
      + thermalRows
      + '<div class="th-totals">' + rowsHtml(rows) + '</div>'
      + (sale?.customer_id ? '<div class="th-totals">' + rowsHtml(accRows) + '<p class="th-balance">' + esc(balanceLine) + '</p></div>' : '')
      + '<footer>إعادة الطباعة لا تنشئ حركة جديدة.</footer></article>';

    document.getElementById('invoicePrintRoot')?.remove();
    document.body.classList.remove('view-thermal');
    document.body.insertAdjacentHTML('beforeend', '<div id="invoicePrintRoot" class="invoice-print-overlay"><div class="invoice-print-tools"><button id="closePrint">إغلاق</button><button id="invoiceSaleReturn">مرتجع</button><button id="invoiceSaleDiscount">خصم</button><button id="toggleThermal">معاينة حراري</button><button id="doPrint">طباعة A4</button><button id="doPrintThermal">طباعة حراري</button></div>' + a4 + thermal + '</div>');
    const root = document.getElementById('invoicePrintRoot');
    // Fit the A4 sheet to narrow screens so nothing is cut off on a phone.
    (() => {
      const sheet = root.querySelector('.invoice-sheet.a4');
      if (!sheet) return;
      const avail = (root.clientWidth || window.innerWidth) - 16;
      const scale = Math.min(1, avail / 794);
      if (scale < 1) root.style.setProperty('--fit-scale', scale.toFixed(3));
    })();
    (() => {
      const sheet = root.querySelector('.invoice-sheet.a4');
      const pagesEl = sheet?.querySelector('.inv-pages');
      if (!sheet || !pagesEl) return;
      // عدد الصفحات = محتوى الورقة ÷ المساحة الصالحة جوه نفس الهوامش.
      // (قبل كده كان بيقارن ارتفاع الورقة الكامل — وده دايمًا 297مم بسبب min-height — بالمساحة الصالحة،
      // فكان بيقول صفحتين لأي فاتورة حتى لو داخلة في صفحة.)
      const mmPx = 96 / 25.4;
      const cs = getComputedStyle(sheet);
      const padTop = parseFloat(cs.paddingTop) || 0;
      const padBottom = parseFloat(cs.paddingBottom) || 0;
      const pageContent = (297 * mmPx) - padTop - padBottom;
      const h = Math.max(0, sheet.scrollHeight - padTop - padBottom);
      const pages = Math.max(1, Math.ceil((h - 1) / pageContent));
      const ar = (n) => String(n).replace(/[0-9]/g, (d) => '٠١٢٣٤٥٦٧٨٩'[Number(d)]);
      if (pages > 1) pagesEl.textContent = 'صفحة ١ من ' + ar(pages) + ' — ';
    })();
    document.getElementById('closePrint').onclick = () => { document.body.classList.remove('view-thermal'); document.getElementById('invoicePrintRoot')?.remove(); };
    document.getElementById('invoiceSaleReturn').onclick = () => {
      if (typeof window.openSaleDiscountReturn !== 'function') { alert('شاشة المرتجع غير جاهزة.'); return; }
      document.getElementById('invoicePrintRoot')?.remove();
      window.openSaleDiscountReturn({ invoiceId: inv.id, onDone: () => printInvoice(id) });
    };
    document.getElementById('invoiceSaleDiscount').onclick = () => {
      if (typeof window.openSaleDiscount !== 'function') { alert('شاشة الخصم غير جاهزة.'); return; }
      document.getElementById('invoicePrintRoot')?.remove();
      window.openSaleDiscount({ invoiceId: inv.id, onDone: () => printInvoice(id) });
    };
    document.getElementById('toggleThermal').onclick = (e) => {
      const on = document.body.classList.toggle('view-thermal');
      e.currentTarget.textContent = on ? 'معاينة A4' : 'معاينة حراري';
    };
    root.querySelectorAll('[data-rev-return]').forEach((btn) => {
      btn.onclick = async () => {
        const num = prompt('رقم مستند عكس المرتجع:');
        if (!num) return;
        const reason = prompt('سبب عكس المرتجع (٣ حروف على الأقل):');
        if (!reason) return;
        const { error } = await client.rpc('post_sale_return_reversal', { p_return_id: btn.dataset.revReturn, p_document_number: num, p_reason: reason, p_reversal_date: new Date().toISOString().slice(0, 10) });
        if (error) { alert('مرفوض: ' + error.message); return; }
        printInvoice(id);
      };
    });
    root.querySelectorAll('[data-rev-discount]').forEach((btn) => {
      btn.onclick = async () => {
        const num = prompt('رقم مستند عكس الخصم:');
        if (!num) return;
        const reason = prompt('سبب عكس الخصم (٣ حروف على الأقل):');
        if (!reason) return;
        const { error } = await client.rpc('post_sale_discount_reversal', { p_discount_id: btn.dataset.revDiscount, p_document_number: num, p_reason: reason, p_reversal_date: new Date().toISOString().slice(0, 10) });
        if (error) { alert('مرفوض: ' + error.message); return; }
        printInvoice(id);
      };
    });
    const doPrint = (mode) => {
      document.getElementById('invoicePageSize')?.remove();
      const st = document.createElement('style');
      st.id = 'invoicePageSize';
      if (mode === 'thermal') {
        document.body.classList.add('view-thermal');
        const th = document.querySelector('#invoicePrintRoot .invoice-sheet.thermal');
        const px = th ? th.getBoundingClientRect().height : 0;
        const hmm = Math.max(60, Math.ceil((px * 25.4) / 96) + 8);
        st.textContent = '@page{size:80mm ' + hmm + 'mm;margin:0}';
      } else {
        st.textContent = '@page{size:A4;margin:8mm}';
      }
      document.head.appendChild(st);
      document.body.classList.remove('printing-invoice', 'printing-thermal');
      document.body.classList.add(mode === 'thermal' ? 'printing-thermal' : 'printing-invoice');
      window.print();
      setTimeout(() => document.body.classList.remove('printing-invoice', 'printing-thermal'), 400);
    };
    document.getElementById('doPrint').onclick = () => doPrint('a4');
    document.getElementById('doPrintThermal').onclick = () => doPrint('thermal');
  }
  window.__printMasna3iInvoice = printInvoice;
})();
