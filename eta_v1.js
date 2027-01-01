/* ETA e-invoice foundation — FOUNDATION ONLY, DISABLED.
   Nothing here talks to the Tax Authority: no endpoint, no keys, no registration.
   submit() refuses while CONFIG.enabled is false, and the UI shows the section as locked.
   Turning it on later means: set CONFIG.enabled = true, fill CONFIG.apiBase + credentials
   server-side (never in this file), then implement the transport inside submit(). */
(() => {
  const IS_AR = String((window.BRAND && window.BRAND.locale) || 'ar').toLowerCase().startsWith('ar');
  const T = (ar, en) => (IS_AR ? ar : en);

  const CONFIG = {
    enabled: false,          // hard switch — stays false until the owner activates it
    apiBase: '',             // e.g. https://api.invoicing.eta.gov.eg/api — empty on purpose
    environment: 'none',     // 'none' | 'preprod' | 'production'
    documentTypeVersion: '1.0',
    activityCode: '',        // taxpayer activity code, filled when registered
  };

  const STATUS = ['not_sent', 'queued', 'sent', 'accepted', 'rejected'];
  const STATUS_LABEL = {
    not_sent: T('لسه ما اتبعتتش', 'Not sent'),
    queued: T('في الانتظار', 'Queued'),
    sent: T('اتبعتت', 'Sent'),
    accepted: T('مقبولة', 'Accepted'),
    rejected: T('مرفوضة', 'Rejected'),
  };

  const enabled = () => CONFIG.enabled === true;
  const statusOf = (row) => {
    const s = row && row.eta_status;
    return STATUS.indexOf(s) >= 0 ? s : 'not_sent';
  };

  // Builds the ETA-shaped document from local data only. Pure function: no I/O.
  function buildPayload({ factory, customer, invoice, lines }) {
    const now = new Date().toISOString();
    const f = factory || {};
    const c = customer || {};
    const inv = invoice || {};
    const rows = (lines || []).map((l, i) => ({
      lineNumber: String(i + 1),
      description: l.description || l.model_name || '',
      itemType: l.tax_item_code ? 'GS1' : 'EGS',
      itemCode: l.tax_item_code || l.model_code || '',
      unitType: l.unit_type || 'EA',
      quantity: Number(l.quantity || 0),
      unitValue: { currencySold: 'EGP', amountEGP: Number(l.unit_price || 0) },
      salesTotal: Number(l.line_total || 0),
      discount: { amount: Number(l.discount || 0) },
      netTotal: Number(l.net_total || 0),
      total: Number(l.net_total || 0),
      taxableItems: [],
    }));
    return {
      issuer: {
        type: 'B',
        id: f.tax_registration_number || '',
        name: f.name || '',
        address: { country: 'EG', governate: '', regionCity: '', street: f.address || '' },
      },
      receiver: {
        type: c.tax_registration_number ? 'B' : 'P',
        id: c.tax_registration_number || '',
        name: c.name || '',
        address: { country: 'EG', governate: '', regionCity: '', street: c.address || '' },
      },
      documentType: 'I',
      documentTypeVersion: CONFIG.documentTypeVersion,
      dateTimeIssued: inv.eta_submitted_at || now,
      taxpayerActivityCode: CONFIG.activityCode || '',
      internalID: inv.invoice_number || '',
      invoiceLines: rows,
      totalSalesAmount: Number(inv.invoice_total || 0),
      totalDiscountAmount: Number(inv.discount_total || 0),
      netAmount: Number(inv.net_total || 0),
      totalAmount: Number(inv.net_total || 0),
      taxTotals: [],
      _meta: { builtLocally: true, sent: false, environment: CONFIG.environment },
    };
  }

  // Disabled by design: refuses and reports the reason. Never performs a network call.
  async function submit() {
    if (!enabled()) {
      return { ok: false, reason: 'eta-disabled', message: T('الفاتورة الإلكترونية لسه مش مفعّلة.', 'E-invoicing is not active yet.') };
    }
    return { ok: false, reason: 'eta-transport-not-implemented', message: T('الإرسال لسه مش متبني.', 'The transport layer is not built yet.') };
  }

  // Settings panel body: always visible, always locked until the switch is on.
  function renderPanel() {
    const rows = STATUS.map((s) => `<span class="status-pill ${s === 'accepted' ? 'ok' : s === 'rejected' ? 'warning' : 'neutral'}">${STATUS_LABEL[s]}</span>`).join(' ');
    return `
      <div class="panel form-panel" id="etaPanel">
        <h3>${T('الفاتورة الإلكترونية (ETA)', 'E-invoice (ETA)')} <span class="status-pill neutral">${T('مقفولة', 'Locked')}</span></h3>
        <p class="muted">${T('الأساس متبني ومقفول: مفيش أي اتصال بمصلحة الضرائب، ومفيش مفاتيح، ومفيش تسجيل. الفواتير الحالية زي ما هي.',
                             'The foundation is built and switched off: no connection to the Tax Authority, no keys, no registration. Current invoices are unchanged.')}</p>
        <div class="report-line"><span>${T('حالة الإرسال', 'Submission')}</span><strong>${enabled() ? T('مفعّلة', 'Active') : T('مقفولة', 'Locked')}</strong></div>
        <div class="report-line"><span>${T('البيئة', 'Environment')}</span><strong>${CONFIG.environment}</strong></div>
        <div class="report-line"><span>${T('رقم تسجيل المصنع الضريبي', 'Factory tax registration')}</span><strong>${(window.__masna3iFactory && window.__masna3iFactory.tax_registration_number) || T('غير مسجل', 'Not set')}</strong></div>
        <p class="muted" style="margin-top:10px">${T('حالات الفاتورة لما تتفعّل:', 'Invoice states once it is activated:')} ${rows}</p>
        <p class="muted">${T('محتاج قبل التفعيل: تسجيل المصنع عند الضريبة، مفاتيح الـAPI على السيرفر، كود GS1/EGS لكل صنف، واعتماد محمد.', 'Needed before activation: factory registration with the Tax Authority, server-side API credentials, a GS1/EGS code per item, and the owner approval.')}</p>
      </div>`;
  }

  window.ETA = { config: CONFIG, enabled, statusOf, buildPayload, submit, renderPanel, STATUS, STATUS_LABEL };
})();
