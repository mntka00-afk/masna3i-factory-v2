(() => {
  if (!document.getElementById('app')) return;

  function esc(v) {
    return String(v ?? '').replace(/[&<>'"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', "'": '&#039;', '"': '&quot;' }[c]));
  }

  async function factorySettingsView() {
    const c = window.__masna3iClient;
    const fid = window.__masna3iFactory?.id || state.factory?.id;
    if (!c || !fid) {
      document.getElementById('view').innerHTML = '<div class="panel empty-state"><b>تعذر تحميل المصنع</b><span>سجّل الدخول مرة أخرى.</span></div>';
      return;
    }
    const { data: f, error } = await c.from('factories')
      .select('id,name,logo_data_url,phones,whatsapp,address,whatsapp_qr_data_url').eq('id', fid).single();
    if (error) {
      document.getElementById('view').innerHTML = `<div class="panel empty-state"><b>تعذر قراءة بيانات المصنع</b><span>${esc(error.message)}</span></div>`;
      return;
    }

    let logoValue = f.logo_data_url || '';
    let waQrValue = f.whatsapp_qr_data_url || '';

    document.getElementById('view').innerHTML = `
      <section class="hero">
        <div><h2>إعدادات المصنع</h2><p>الاسم واللوجو والأرقام اللي بتظهر على الفاتورة. مفيش أي اسم أو لوجو متحفّر في الكود.</p></div>
        <div class="hero-actions"><button class="button" id="saveFactorySettings">حفظ الإعدادات</button></div>
      </section>
      <div class="panel form-panel">
        <div class="form-grid">
          <label>اسم المصنع*<input id="facName" maxlength="160" value="${esc(f.name || '')}" /></label>
          <label>رقم واتساب (بصيغة دولية بدون +)<input id="facWa" dir="ltr" placeholder="201234567890" value="${esc(f.whatsapp || '')}" /></label>
        </div>
        <label>أرقام التليفون (كل رقم في سطر)<textarea id="facPhones" rows="3" dir="ltr" placeholder="01000000000">${esc((f.phones || []).join('\n'))}</textarea></label>
        <label>العنوان (اختياري)<textarea id="facAddress" rows="2">${esc(f.address || '')}</textarea></label>
        <label>لوجو المصنع (PNG/JPG/SVG — أقل من 400 كيلوبايت)
          <input id="facLogoFile" type="file" accept="image/png,image/jpeg,image/svg+xml,image/webp" />
        </label>
        <div class="logo-preview" id="logoPreview">${logoValue ? `<img src="${esc(logoValue)}" alt="لوجو المصنع" />` : '<span>مفيش لوجو محفوظ</span>'}</div>
        <button type="button" class="button secondary" id="clearLogo">مسح اللوجو</button>
        <label>صورة كود واتساب (من واتساب بزنس — PNG/JPG أقل من 400 كيلوبايت)
          <input id="facWaQrFile" type="file" accept="image/png,image/jpeg,image/webp" />
        </label>
        <div class="logo-preview" id="waQrPreview">${waQrValue ? `<img src="${esc(waQrValue)}" alt="كود واتساب" />` : '<span>مفيش صورة كود محفوظة — لو الرقم متسجل هيظهر كود مولّد تلقائيًا كبديل</span>'}</div>
        <button type="button" class="button secondary" id="clearWaQr">مسح صورة الكود</button>
        <p class="muted">اللي بيتحفظ هنا هو اللي بيطبع على الفاتورة (A4 و80mm).</p>
      </div>
      ${window.ETA ? window.ETA.renderPanel() : ''}
      <div class="panel form-panel">
        <h3>فحص سلامة البيانات</h3>
        <p class="muted">فحص للقراءة فقط. شغّله قبل عرض أو قبل ما تبدأ بيانات حقيقية: بيدور على صفوف يتيمة — بند بيعة من غير بيعته، أو تخصيص بضاعة جاهزة من غير اللوط أو من غير البند اللي بيخصه.</p>
        <button type="button" class="button secondary" id="runConsistency">افحص دلوقتي</button>
        <div id="consistencyResult" class="muted" style="margin-top:12px"></div>
      </div>`;

    const fileInput = document.getElementById('facLogoFile');
    fileInput.onchange = () => {
      const file = fileInput.files?.[0];
      if (!file) return;
      if (file.size > 400 * 1024) { alert('اللوجو أكبر من 400 كيلوبايت — صغّره الأول.'); fileInput.value = ''; return; }
      const reader = new FileReader();
      reader.onload = () => {
        logoValue = String(reader.result || '');
        document.getElementById('logoPreview').innerHTML = `<img src="${esc(logoValue)}" alt="لوجو المصنع" />`;
      };
      reader.readAsDataURL(file);
    };
    const waQrInput = document.getElementById('facWaQrFile');
    waQrInput.onchange = () => {
      const file = waQrInput.files?.[0];
      if (!file) return;
      if (file.size > 400 * 1024) { alert('صورة الكود أكبر من 400 كيلوبايت — صغّرها الأول.'); waQrInput.value = ''; return; }
      const reader = new FileReader();
      reader.onload = () => {
        waQrValue = String(reader.result || '');
        document.getElementById('waQrPreview').innerHTML = `<img src="${esc(waQrValue)}" alt="كود واتساب" />`;
      };
      reader.readAsDataURL(file);
    };
    document.getElementById('clearWaQr').onclick = () => {
      waQrValue = '';
      waQrInput.value = '';
      document.getElementById('waQrPreview').innerHTML = '<span>مفيش صورة كود محفوظة — لو الرقم متسجل هيظهر كود مولّد تلقائيًا كبديل</span>';
    };
    document.getElementById('clearLogo').onclick = () => {
      logoValue = '';
      fileInput.value = '';
      document.getElementById('logoPreview').innerHTML = '<span>مفيش لوجو محفوظ</span>';
    };

    document.getElementById('runConsistency').onclick = async (e) => {
      const btn = e.currentTarget;
      const box = document.getElementById('consistencyResult');
      btn.disabled = true; btn.textContent = 'جارٍ الفحص…';
      box.innerHTML = '';
      const { data, error } = await c.rpc('data_consistency_check');
      btn.disabled = false; btn.textContent = 'افحص دلوقتي';
      if (error) { box.innerHTML = `<b>تعذر الفحص</b><div>${esc(error.message)}</div>`; return; }
      const rows = data || [];
      if (!rows.length) { box.innerHTML = '<b>سليم</b><div>مفيش أي صف يتيم في المصنع ده.</div>'; return; }
      const body = rows.map((r) => `<tr><td>${esc(r.check_label)}</td><td dir="ltr">${esc(r.table_name)}</td><td dir="ltr">${esc(String(r.row_id || '').slice(0, 8))}</td><td dir="ltr">${esc(r.detail)}</td></tr>`).join('');
      box.innerHTML = `<b>لقيت ${rows.length} صف محتاج مراجعة</b><div class="table-wrap"><table><thead><tr><th>النوع</th><th>الجدول</th><th>الصف</th><th>التفاصيل</th></tr></thead><tbody>${body}</tbody></table></div>`;
    };

    document.getElementById('saveFactorySettings').onclick = async (e) => {
      const btn = e.currentTarget;
      const name = document.getElementById('facName').value.trim();
      if (!name) { alert('اسم المصنع مطلوب.'); return; }
      const phones = document.getElementById('facPhones').value.split('\n').map((s) => s.trim()).filter(Boolean);
      const whatsapp = document.getElementById('facWa').value.replace(/[^0-9]/g, '');
      const address = document.getElementById('facAddress').value.trim();
      btn.disabled = true; btn.textContent = 'جارٍ الحفظ…';
      const { error: upErr } = await c.from('factories')
        .update({ name, phones, whatsapp: whatsapp || null, address: address || null, logo_data_url: logoValue || null, whatsapp_qr_data_url: waQrValue || null })
        .eq('id', fid);
      btn.disabled = false; btn.textContent = 'حفظ الإعدادات';
      if (upErr) { alert('مرفوض: ' + upErr.message); return; }
      window.__masna3iFactory = { ...(window.__masna3iFactory || {}), id: fid, name, phones, whatsapp, address, logo_data_url: logoValue || null, whatsapp_qr_data_url: waQrValue || null };
      if (state.factory) state.factory = { ...state.factory, name };
      const chip = document.querySelector('.factory-chip b');
      if (chip) chip.textContent = name;
      if (typeof setStatus === 'function') setStatus('تم حفظ إعدادات المصنع.');
    };
  }

  window.factorySettingsView = factorySettingsView;
})();
