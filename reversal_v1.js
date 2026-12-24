(() => {
  // إلغاء مستند مالي: مصروف، تحصيل عميل، دفع مورد.
  // المستند الأصلي ما بيتعدلش؛ الإلغاء مستند جديد برقم وسبب.
  const CONFIG = {
    expense: {
      title: 'إلغاء مصروف',
      rpc: 'post_expense_reversal',
      idParam: 'p_expense_id',
      prefix: 'CAN-EXP-',
    },
    collection: {
      title: 'إلغاء تحصيل',
      rpc: 'post_collection_reversal',
      idParam: 'p_collection_id',
      prefix: 'CAN-COL-',
    },
    supplier_payment: {
      title: 'إلغاء دفعة مورد',
      rpc: 'post_supplier_payment_reversal',
      idParam: 'p_supplier_payment_id',
      prefix: 'CAN-PAY-',
    },
    sale_invoice: {
      title: 'إلغاء فاتورة بيع',
      rpc: 'cancel_sale_invoice',
      idParam: 'p_invoice_id',
      prefix: 'CAN-INV-',
      dateParam: 'p_cancel_date',
      outcome: true,
      outcomes: [
        { value: 'good_ready', label: 'رجعت سليمة', hint: 'القطع ترجع للجاهز للبيع' },
        { value: 'scrap', label: 'رجعت مخربوطة', hint: 'لوط تالف — مش للبيع' },
        { value: 'lost', label: 'ضاعت / اتلفت', hint: 'مفيش قطع ترجع للمخزون' },
      ],
      note: 'الإلغاء بيرجّع كل القطع للمخزون ويشيل مديونية الفاتورة، والتحصيلات تفضل محسوبة للعميل. الإلغاء مستند مرقّم برقم وسبب.',
    },
  };

  const today = () => new Date().toISOString().slice(0, 10);
  const suggestion = (prefix) => prefix + String(Date.now()).slice(-6);

  window.cancelFinancialDocument = function ({ kind, id, label, onDone }) {
    const cfg = CONFIG[kind];
    if (!cfg || !id) return;
    const existing = document.getElementById('cancelDocumentModal');
    if (existing) existing.remove();

    const el = document.createElement('div');
    el.id = 'cancelDocumentModal';
    el.className = 'modal-backdrop';
    el.innerHTML = `<div class="modal-card" role="dialog" aria-modal="true" aria-labelledby="cancelDocTitle">
      <div class="modal-head"><div><span class="eyebrow">مستند إلغاء</span><h3 id="cancelDocTitle">${escapeHtml(cfg.title)}</h3><span>${escapeHtml(label || '')}</span></div><button type="button" class="modal-close" data-close-cancel>×</button></div>
      <form id="cancelDocForm" class="modal-form">
        <label>رقم مستند الإلغاء*<input name="doc" required maxlength="60" value="${suggestion(cfg.prefix)}" /></label>
        <label>تاريخ الإلغاء*<input name="date" type="date" required value="${today()}" /><span class="subtext">بصيغة يوم-شهر-سنة</span></label>
        ${cfg.outcomes ? `<fieldset class="cancel-outcome" dir="rtl" style="border:1px solid #e2e8f0;border-radius:10px;padding:6px 10px;margin:0;direction:rtl;text-align:right">
          <legend style="font-weight:700;padding:0 6px;font-size:13px">البضاعة رجعت إزاي؟*</legend>
          ${cfg.outcomes.map((o) => `<div dir="rtl" style="display:grid;grid-template-columns:auto auto;justify-content:start;column-gap:8px;align-items:baseline;margin:2px 0;direction:rtl">
            <input id="oc-${o.value}" type="radio" name="outcome" value="${o.value}" required style="margin:0;width:auto;align-self:center" />
            <label for="oc-${o.value}" style="display:block;margin:0;padding:0;cursor:pointer;text-align:right;font-weight:600;font-size:13px;line-height:1.5">
              ${escapeHtml(o.label)}<span class="subtext" style="font-weight:400;font-size:11px"> — ${escapeHtml(o.hint)}</span>
            </label>
          </div>`).join('')}
        </fieldset>` : ''}
        <label>سبب الإلغاء*<textarea name="reason" rows="3" required minlength="3" maxlength="300" placeholder="مثال: المبلغ غلط / العميل دفع بالغلط / دفعة على مورد غلط"></textarea></label>
        <p class="subtext">${escapeHtml(cfg.note || 'المستند الأصلي مش هيتغير ومش هيتمسح. الإلغاء مستند جديد بيعكس أثره في الخزنة والأرصدة، وبيظهر في التقارير.')}</p>
        <div id="cancelDocStatus" class="modal-status"></div>
        <div class="modal-actions"><button type="button" class="button secondary" data-close-cancel>رجوع</button><button type="submit" class="button">حفظ الإلغاء</button></div>
      </form>
    </div>`;
    document.body.appendChild(el);
    el.addEventListener('click', (e) => {
      if (e.target === el || e.target.closest('[data-close-cancel]')) el.remove();
    });

    el.querySelector('#cancelDocForm').addEventListener('submit', async (e) => {
      e.preventDefault();
      const form = e.currentTarget;
      const status = el.querySelector('#cancelDocStatus');
      const submit = form.querySelector('button[type="submit"]');
      const fd = new FormData(form);
      const reason = String(fd.get('reason') || '').trim();
      const doc = String(fd.get('doc') || '').trim();
      const outcome = String(fd.get('outcome') || '').trim();
      if (cfg.outcomes && !outcome) {
        status.textContent = 'اختار حالة البضاعة الأول (رجعت سليمة / رجعت مخربوطة / ضاعت).';
        status.className = 'modal-status error';
        return;
      }
      if (reason.length < 3) {
        status.textContent = 'اكتب سبب الإلغاء (٣ حروف على الأقل).';
        status.className = 'modal-status error';
        return;
      }
      submit.disabled = true;
      status.textContent = 'جارٍ حفظ الإلغاء…';
      status.className = 'modal-status info';

      const params = {
        [cfg.idParam]: id,
        p_document_number: doc,
        p_reason: reason,
        [cfg.dateParam || 'p_reversal_date']: String(fd.get('date') || today()),
      };
      if (cfg.outcomes && outcome) params.p_outcome = outcome;
      const db = window.__masna3iClient || client;
      if (!db) {
        status.textContent = 'جلسة النظام غير جاهزة.';
        status.className = 'modal-status error';
        submit.disabled = false;
        return;
      }
      const { error } = await db.rpc(cfg.rpc, params);
      if (error) {
        status.textContent = 'تعذر الإلغاء: ' + error.message;
        status.className = 'modal-status error';
        submit.disabled = false;
        return;
      }
      status.textContent = 'تم تسجيل مستند الإلغاء.';
      status.className = 'modal-status success';
      el.remove();
      if (typeof clearReadCache === 'function') clearReadCache();
      if (typeof onDone === 'function') onDone();
      else if (typeof renderRoute === 'function') renderRoute(true);
    });
  };

  // تفويض عام: أي زرار إلغاء في أي شاشة يفتح نفس المستند.
  document.addEventListener('click', (event) => {
    const map = [
      ['[data-cancel-expense]', 'expense', 'data-cancel-expense'],
      ['[data-cancel-collection]', 'collection', 'data-cancel-collection'],
      ['[data-cancel-payment]', 'supplier_payment', 'data-cancel-payment'],
      ['[data-cancel-invoice]', 'sale_invoice', 'data-cancel-invoice'],
    ];
    for (const [selector, kind, attr] of map) {
      const btn = event.target.closest(selector);
      if (!btn) continue;
      event.preventDefault();
      window.cancelFinancialDocument({ kind, id: btn.getAttribute(attr), label: btn.getAttribute('data-cancel-label') || '' });
      return;
    }
  }, true);
})();
