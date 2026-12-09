const $ = s => document.querySelector(s);
let toastTimer;
function setBusy(b,on,label){if(!b)return;if(on){b.dataset.label=b.textContent;b.disabled=true;if(label)b.textContent=label}else{b.disabled=false;if(b.dataset.label)b.textContent=b.dataset.label}}
const api = async (path, options={}) => {
  const token = localStorage.getItem('menuflow_token');
  const headers = {'Content-Type':'application/json', ...(token?{'Authorization':'Bearer '+token}:{}), ...(options.headers||{})};
  let res;
  try{ res = await fetch('/api'+path,{...options,headers}); }
  catch{ throw new Error('Sem conexão com o servidor. Tente novamente.'); }
  const data = await res.json().catch(()=>({}));
  if(!res.ok){
    const d = data.detail;                       // texto simples ou {message, fields, code}
    const err = new Error(typeof d==='string' ? d : (d && d.message) || 'Não foi possível concluir a operação');
    err.status = res.status;
    if(d && typeof d==='object'){ err.fields = d.fields || {}; err.code = d.code; }
    if(res.status===401 && token && path!=='/login'){ localStorage.removeItem('menuflow_token'); toast('Sessão expirada. Entre novamente.'); setTimeout(()=>location.reload(),1200); }
    throw err;
  }
  return data;
};
const money = n => Number(n||0).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
const esc = s => String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
let currentPage='dashboard', editId=null, modalType=null, cached={}, loginRole='admin';
const titles={dashboard:'Visão geral',products:'Cardápio digital',stock:'Controle de estoque',employees:'Gerenciamento da equipe',reports:'Relatórios financeiros',payments:'Pagamentos',kitchen:'Produção da cozinha'};
function toast(msg){const t=$('#toast');t.textContent=msg;t.classList.remove('hidden');setTimeout(()=>t.classList.add('hidden'),2800)}
// Login: cada conta pertence a um único restaurante; o administrador geral usa credenciais configuradas no Render.
function setLoginMode(mode){
  loginRole = mode;
  $('#adminMode').classList.toggle('selected', mode==='admin');
  $('#platformMode').classList.toggle('selected', mode==='platform');
  $('#restaurantRequestBtn').classList.toggle('hidden', mode==='platform');
  $('.login-divider').classList.toggle('hidden', mode==='platform');
  $('#loginHint').textContent = mode==='platform' ? 'Acesso do administrador geral do MenuFlow.' : 'Use seu e-mail e senha cadastrados.';
  $('#loginError').textContent = '';
}
$('#adminMode').onclick = () => setLoginMode('admin');
$('#platformMode').onclick = () => setLoginMode('platform');
setLoginMode('admin');
$('#restaurantRequestBtn').onclick = () => openSignup();   // (antes havia $('#registerClientBtn').remove() — elemento inexistente que travava o script inteiro)
$('#loginForm').addEventListener('submit', async e => {
  e.preventDefault();
  const btn = $('#loginForm button.primary'); $('#loginError').textContent = ''; setBusy(btn, true, 'Entrando…');
  try{
    const result = await api('/login',{method:'POST',body:JSON.stringify({username:$('#username').value,password:$('#password').value})});
    localStorage.setItem('menuflow_token',result.token);
    $('#loginScreen').classList.add('hidden');
    if(result.role==='platform'){ $('#platformScreen').classList.remove('hidden'); await renderPlatform(); }
    else { $('#app').classList.remove('hidden'); $('.sidebar-bottom b').textContent=result.user||'Administrador'; $('.sidebar-bottom small').textContent=result.restaurant||'Restaurante'; $('.top-actions span:nth-child(2)').textContent=result.restaurant||'Operação ativa'; navigate('dashboard'); }
  }catch(err){
    if(err.code==='EMAIL_NOT_VERIFIED') openVerify($('#username').value.trim().toLowerCase(), {notice:err.message});
    else $('#loginError').textContent = err.message;
  }finally{ setBusy(btn, false); }
});
$('#platformLogout').onclick=()=>{localStorage.removeItem('menuflow_token');location.reload()};
$('#logout').onclick=()=>{localStorage.removeItem('menuflow_token');location.reload();};
$('#nav').addEventListener('click',e=>{const b=e.target.closest('[data-page]');if(b)navigate(b.dataset.page)});
function navigate(page){currentPage=page;$('#pageTitle').textContent=titles[page];document.querySelectorAll('.nav-item').forEach(b=>b.classList.toggle('active',b.dataset.page===page));renderPage()}
async function renderPage(){const c=$('#content');c.innerHTML='<div class="empty">Carregando dados…</div>';try{if(currentPage==='dashboard') c.innerHTML=await dashboardHTML();if(currentPage==='products') c.innerHTML=productsHTML(await api('/products'));if(currentPage==='stock') c.innerHTML=stockHTML(await api('/stock'));if(currentPage==='employees') c.innerHTML=employeesHTML(await api('/employees'));if(currentPage==='reports') c.innerHTML=reportsHTML(await api('/reports'));if(currentPage==='payments') c.innerHTML=paymentsHTML(await api('/payments'),await api('/reports'));if(currentPage==='kitchen') c.innerHTML=kitchenHTML(await api('/orders'));}catch(e){c.innerHTML=`<div class="panel">Erro ao carregar: ${esc(e.message)}</div>`}}
async function dashboardHTML(){const [d,orders,products,stock]=await Promise.all([api('/dashboard'),api('/orders'),api('/products'),api('/stock')]);cached={orders,products,stock};return `
<div class="welcome"><div><h3>Bom dia, Administrador 👋</h3><p>Acompanhe o desempenho e a operação do seu restaurante.</p></div><div class="date-pill">◷ ${new Date().toLocaleDateString('pt-BR',{weekday:'short',day:'2-digit',month:'short',year:'numeric'})}</div></div>
<div class="stats">
<div class="stat-card"><div class="stat-head">Vendas registradas <span class="stat-icon">＄</span></div><div class="stat-value">${money(d.sales)}</div><div class="stat-note"><strong>●</strong> Total recebido em pagamentos</div></div>
<div class="stat-card"><div class="stat-head">Pedidos em aberto <span class="stat-icon">▤</span></div><div class="stat-value">${d.open_orders}</div><div class="stat-note">Pedidos aguardando ou em preparo</div></div>
<div class="stat-card"><div class="stat-head">Estoque baixo <span class="stat-icon">▧</span></div><div class="stat-value">${d.low_stock}</div><div class="stat-note">${d.low_stock?'Itens precisam de reposição':'Tudo dentro do nível mínimo'}</div></div>
<div class="stat-card"><div class="stat-head">Equipe ativa <span class="stat-icon">♙</span></div><div class="stat-value">${d.active_employees}</div><div class="stat-note">Colaboradores ativos cadastrados</div></div></div>
<div class="section-head"><div><h3>Acesso rápido</h3><p>Entre diretamente nos módulos principais</p></div></div>
<div class="shortcuts">${[['products','▤','Cardápio digital','Gerencie pratos e preços'],['stock','▧','Controle de estoque','Acompanhe ingredientes'],['employees','♙','Equipe','Gerencie colaboradores'],['reports','▥','Relatórios financeiros','Analise resultados'],['payments','＄','Pagamentos','Consulte transações'],['kitchen','♨','Produção da cozinha','Atualize pedidos']].map(a=>`<button class="shortcut" data-go="${a[0]}"><span class="shortcut-icon">${a[1]}</span><span><b>${a[2]}</b><small>${a[3]}</small></span></button>`).join('')}</div>
<div class="section-head"><div><h3>Pedidos recentes</h3><p>Acompanhe o andamento dos últimos pedidos</p></div><button class="secondary" data-go="kitchen">Ver produção →</button></div>
<div class="panel">${orders.slice(0,4).map(o=>`<div class="order-row"><div class="order-id">#${o.id}</div><div class="order-desc"><b>${esc(o.customer)}</b><small>${esc(o.items)}</small></div><span class="pill ${statusClass(o.status)}">${esc(o.status)}</span><div class="price">${money(o.total)}</div></div>`).join('')||'<div class="empty">Nenhum pedido cadastrado.</div>'}</div>`}
function statusClass(s){return s==='Aguardando'||s==='Pendente'?'pending':s==='Em preparo'?'prep':s==='Baixo'?'low':''}
function productsHTML(items){cached.products=items;return `<div class="toolbar"><input id="tableSearch" class="search" placeholder="⌕  Buscar produto..." oninput="filterRows()"><select id="categoryFilter" onchange="filterRows()"><option value="">Todas as categorias</option>${[...new Set(items.map(x=>x.category))].map(x=>`<option>${esc(x)}</option>`).join('')}</select><button class="primary" onclick="openForm('product')">＋ Novo produto</button></div><div class="table-panel"><div class="table-top"><h3>Produtos do cardápio</h3><small>${items.length} produtos cadastrados</small></div><table id="dataTable"><thead><tr><th>PRODUTO</th><th>CATEGORIA</th><th>PREÇO</th><th>TEMPO</th><th>DISPONIBILIDADE</th><th>AÇÕES</th></tr></thead><tbody>${items.map(p=>`<tr data-search="${esc((p.name+' '+p.category).toLowerCase())}" data-category="${esc(p.category)}"><td><strong>${esc(p.name)}</strong><br><small>${esc(p.description)}</small></td><td>${esc(p.category)}</td><td><strong>${money(p.price)}</strong></td><td>${p.prep_minutes} min</td><td><span class="pill ${p.available?'':'off'}">${p.available?'Disponível':'Indisponível'}</span></td><td><div class="row-actions"><button class="secondary" onclick="editItem('product',${p.id})">Editar</button><button class="secondary danger" onclick="removeProduct(${p.id})">Excluir</button></div></td></tr>`).join('')}</tbody></table>${items.length?'':'<div class="empty">Cadastre o primeiro produto para começar.</div>'}</div>`}
function stockHTML(items){cached.stock=items;return `<div class="toolbar"><input id="tableSearch" class="search" placeholder="⌕  Buscar ingrediente..." oninput="filterRows()"><button class="secondary" onclick="openMovement()">⇄ Movimentar estoque</button><button class="primary" onclick="openForm('stock')">＋ Novo item</button></div><div class="table-panel"><div class="table-top"><h3>Inventário</h3><small>${items.filter(x=>x.quantity<x.minimum).length} itens com estoque baixo</small></div><table id="dataTable"><thead><tr><th>ITEM</th><th>CATEGORIA</th><th>QUANTIDADE</th><th>MÍNIMO</th><th>STATUS</th><th>AÇÕES</th></tr></thead><tbody>${items.map(s=>`<tr data-search="${esc((s.name+' '+s.category).toLowerCase())}"><td><strong>${esc(s.name)}</strong></td><td>${esc(s.category)}</td><td>${s.quantity}</td><td>${s.minimum}</td><td><span class="pill ${s.quantity<s.minimum?'low':''}">${s.quantity<s.minimum?'Estoque baixo':'Normal'}</span></td><td><button class="secondary" onclick="editItem('stock',${s.id})">Editar</button></td></tr>`).join('')}</tbody></table></div>`}
function employeesHTML(items){cached.employees=items;return `<div class="toolbar"><input id="tableSearch" class="search" placeholder="⌕  Buscar colaborador..." oninput="filterRows()"><button class="primary" onclick="openForm('employee')">＋ Adicionar funcionário</button></div><div class="table-panel"><div class="table-top"><h3>Equipe cadastrada</h3><small>${items.length} colaboradores</small></div><table id="dataTable"><thead><tr><th>NOME</th><th>CARGO</th><th>CONTATO</th><th>TURNO</th><th>ADMISSÃO</th><th>STATUS</th><th>AÇÕES</th></tr></thead><tbody>${items.map(e=>`<tr data-search="${esc((e.name+' '+e.role).toLowerCase())}"><td><strong>${esc(e.name)}</strong></td><td>${esc(e.role)}</td><td>${esc(e.phone||'—')}</td><td>${esc(e.shift)}</td><td>${esc(e.hire_date||'—')}</td><td><span class="pill ${e.status==='Ativo'?'':'off'}">${esc(e.status)}</span></td><td><button class="secondary" onclick="editItem('employee',${e.id})">Editar</button></td></tr>`).join('')}</tbody></table></div>`}
function reportsHTML(r){const max=Math.max(1,...r.by_method.map(x=>x.total));return `<div class="toolbar"><div><h3 style="margin:0">Resumo financeiro</h3><small style="color:var(--muted)">Indicadores com base nos registros existentes</small></div><button class="primary" onclick="openForm('expense')">＋ Registrar despesa</button></div><div class="report-grid"><div class="report-stat"><small>Vendas recebidas</small><h2>${money(r.sales)}</h2></div><div class="report-stat"><small>Despesas registradas</small><h2>${money(r.expenses)}</h2></div><div class="report-stat"><small>Resultado estimado</small><h2>${money(r.result)}</h2></div><div class="report-stat"><small>Pagamentos recebidos</small><h2>${r.payments_count}</h2></div><div class="report-stat"><small>Ticket médio</small><h2>${money(r.average_ticket)}</h2></div></div><div class="two-col" style="margin-top:18px"><div class="panel"><h3>Receita por forma de pagamento</h3><div class="sub">Distribuição dos valores recebidos</div><div class="bar-list">${r.by_method.map(x=>`<div class="bar-line"><div class="bar-label"><span>${esc(x.method)}</span><b>${money(x.total)}</b></div><div class="bar"><i style="width:${Math.max(3,x.total/max*100)}%"></i></div></div>`).join('')||'<div class="empty">Ainda não há pagamentos.</div>'}</div></div><div class="panel"><h3>Receita por categoria</h3><div class="sub">Soma dos preços cadastrados por categoria (referência de cardápio)</div>${r.by_category.map(x=>`<div class="order-row"><div class="order-desc"><b>${esc(x.category)}</b></div><div class="price">${money(x.total)}</div></div>`).join('')}</div></div>`}
function paymentsHTML(items,r){cached.payments=items;return `<div class="stats"><div class="stat-card"><div class="stat-head">Total recebido</div><div class="stat-value">${money(r.sales)}</div><div class="stat-note">Pagamentos com status Pago</div></div><div class="stat-card"><div class="stat-head">Transações pagas</div><div class="stat-value">${r.payments_count}</div><div class="stat-note">Registros confirmados</div></div><div class="stat-card"><div class="stat-head">Ticket médio</div><div class="stat-value">${money(r.average_ticket)}</div><div class="stat-note">Média por transação</div></div><div class="stat-card"><div class="stat-head">Formas de pagamento</div><div class="stat-value">${new Set(items.map(p=>p.method)).size}</div><div class="stat-note">Métodos registrados</div></div></div><div class="toolbar"><input id="tableSearch" class="search" placeholder="⌕  Buscar cliente..." oninput="filterRows()"><select id="paymentFilter" onchange="filterRows()"><option value="">Todas as formas</option><option>PIX</option><option>Cartão</option><option>Dinheiro</option></select><button class="primary" onclick="openForm('payment')">＋ Registrar pagamento</button></div><div class="table-panel"><div class="table-top"><h3>Transações</h3><button class="secondary" onclick="toast('Caixa fechado com base nos pagamentos registrados.')">Fechar caixa</button></div><table id="dataTable"><thead><tr><th>PEDIDO</th><th>CLIENTE</th><th>VALOR</th><th>FORMA</th><th>DATA / HORA</th><th>STATUS</th></tr></thead><tbody>${items.map(p=>`<tr data-search="${esc(p.customer.toLowerCase())}" data-method="${esc(p.method)}"><td>#${p.order_id||'—'}</td><td><strong>${esc(p.customer)}</strong></td><td><strong>${money(p.amount)}</strong></td><td>${esc(p.method)}</td><td>${esc(p.created_at.replace('T',' '))}</td><td><span class="pill">${esc(p.status)}</span></td></tr>`).join('')}</tbody></table>${items.length?'':'<div class="empty">Nenhuma transação registrada.</div>'}</div>`}
function kitchenHTML(orders){cached.orders=orders;const cols=[['Aguardando','pending'],['Em preparo','prep'],['Concluído','']];return `<div class="toolbar"><div><h3 style="margin:0">Quadro de produção</h3><small style="color:var(--muted)">Atualize os pedidos conforme avançam na cozinha.</small></div><button class="primary" onclick="openForm('order')">＋ Novo pedido</button></div><div class="kitchen-board">${cols.map(([status])=>{const list=orders.filter(o=>o.status===status);return `<div class="kitchen-col"><div class="kitchen-title">${status==='Concluído'?'Concluídos':status}<span class="count">${list.length}</span></div>${list.map(o=>`<div class="kitchen-card"><header><span>Pedido #${o.id}</span><span>${o.prep_minutes} min</span></header><p><b>${esc(o.customer)}</b><br>${esc(o.items)}</p><small>${esc(o.created_at.replace('T',' '))}</small>${status!=='Concluído'?`<button class="${status==='Aguardando'?'primary':'secondary'}" onclick="advanceOrder(${o.id},'${status==='Aguardando'?'Em preparo':'Concluído'}')">${status==='Aguardando'?'▶ Iniciar preparo':'✓ Concluir pedido'}</button>`:`<span class="pill">Pronto para entrega</span>`}</div>`).join('')||'<div class="empty">Nenhum pedido nesta etapa.</div>'}</div>`}).join('')}</div>`}
document.addEventListener('click',e=>{const b=e.target.closest('[data-go]');if(b)navigate(b.dataset.go)});
window.openMovement=async()=>{try{const list=await api('/stock');if(!list.length){toast('Cadastre um item primeiro');return;}const id=prompt('ID do item:\n'+list.map(x=>x.id+' - '+x.name).join('\n'));if(!id)return;const kind=prompt('Movimento: Entrada ou Saída?');if(!['Entrada','Saída'].includes(kind))return;const quantity=Number(prompt('Quantidade:'));if(!quantity||quantity<=0)return;const note=prompt('Observação (opcional):')||'';await api('/stock/movements',{method:'POST',body:JSON.stringify({stock_id:Number(id),kind,quantity,note})});toast('Movimentação registrada');renderPage();}catch(err){toast(err.message)}};
window.filterRows=()=>{const q=($('#tableSearch')?.value||'').toLowerCase(),cat=$('#categoryFilter')?.value||'',method=$('#paymentFilter')?.value||'';document.querySelectorAll('#dataTable tbody tr').forEach(tr=>tr.style.display=((tr.dataset.search||'').includes(q)&&(!cat||tr.dataset.category===cat)&&(!method||tr.dataset.method===method))?'':'none')};
const forms={
product:{title:'Cadastro de produto',fields:[['name','Nome do produto','text',true],['category','Categoria','select',true,['Lanches','Pratos principais','Acompanhamentos','Bebidas','Sobremesas','Geral']],['price','Preço (R$)','number',true],['description','Descrição','textarea',false],['ingredients','Ingredientes','textarea',false],['prep_minutes','Tempo de preparo (min)','number',false],['available','Disponível no cardápio','checkbox',false]]},
stock:{title:'Item de estoque',fields:[['name','Nome do item','text',true],['category','Categoria','text',false],['quantity','Quantidade atual','number',true],['minimum','Quantidade mínima','number',true]]},
employee:{title:'Cadastro de funcionário',fields:[['name','Nome completo','text',true],['role','Cargo','select',true,['Cozinheiro','Atendente','Garçom','Gerente','Caixa','Auxiliar de cozinha']],['phone','Telefone / contato','tel',false],['shift','Turno','select',true,['Manhã','Tarde','Noite','Integral']],['hire_date','Data de admissão','date',false],['status','Status','select',true,['Ativo','Inativo']]]},
payment:{title:'Registrar pagamento',fields:[['order_id','Número do pedido (opcional)','number',false],['customer','Cliente / mesa','text',true],['amount','Valor recebido (R$)','number',true],['method','Forma de pagamento','select',true,['PIX','Cartão','Dinheiro']],['status','Status','select',true,['Pago','Pendente']]]},
order:{title:'Novo pedido',fields:[['customer','Cliente / mesa','text',true],['items','Itens do pedido','textarea',true],['total','Valor total (R$)','number',true],['prep_minutes','Tempo estimado (min)','number',true]]},
expense:{title:'Registrar despesa',fields:[['description','Descrição da despesa','text',true],['amount','Valor (R$)','number',true]]}
};
function openForm(type,data={}){modalType=type;editId=data.id||null;const cfg=forms[type];$('#modalTitle').textContent=editId?'Editar '+cfg.title.toLowerCase():cfg.title;$('#modalFields').innerHTML=cfg.fields.map(([key,label,kind,required,opts])=>{const val=data[key]??(key==='available'?true:key==='status'?(type==='payment'?'Pago':'Ativo'):key==='prep_minutes'?15:'');let input='';if(kind==='select')input=`<select name="${key}" ${required?'required':''}>${opts.map(o=>`<option ${String(val)===o?'selected':''}>${o}</option>`).join('')}</select>`;else if(kind==='textarea')input=`<textarea name="${key}" ${required?'required':''}>${esc(val)}</textarea>`;else if(kind==='checkbox')input=`<input name="${key}" type="checkbox" ${val?'checked':''}>`;else input=`<input name="${key}" type="${kind}" ${required?'required':''} ${kind==='number'?'step="0.01" min="0"':''} value="${esc(val)}">`;return `<div class="field ${kind==='textarea'?'full-span':''} ${kind==='checkbox'?'checkbox-field':''}">${kind==='checkbox'?input+`<label>${label}</label>`:`<label>${label}</label>`+input}</div>`}).join('');$('#modal').classList.remove('hidden')}
function closeModal(){$('#modal').classList.add('hidden')}
$('#closeModal').onclick=closeModal;$('#cancelModal').onclick=closeModal;
window.openForm=openForm;
window.editItem=async(type,id)=>{try{const list=await api(type==='product'?'/products':type==='stock'?'/stock':'/employees');const item=list.find(x=>x.id===id);openForm(type,item||{})}catch(e){toast(e.message)}};
$('#modalForm').addEventListener('submit',async e=>{e.preventDefault();const data={};for(const el of e.target.elements){if(!el.name)continue;data[el.name]=el.type==='checkbox'?el.checked:el.value}for(const k of ['price','prep_minutes','quantity','minimum','amount','total','order_id'])if(data[k]!==undefined&&data[k]!=='')data[k]=Number(data[k]);if(data.available!==undefined)data.available=!!data.available;try{if(modalType==='expense')await api('/expenses',{method:'POST',body:JSON.stringify(data)});else{const endpoint={product:'/products',stock:'/stock',employee:'/employees',payment:'/payments',order:'/orders'}[modalType];const method=editId?'PUT':'POST';const path=editId?`${endpoint}/${editId}`:endpoint;await api(path,{method,body:JSON.stringify(data)});}closeModal();toast('Informações salvas com sucesso!');renderPage()}catch(err){toast(err.message)}});
window.removeProduct=async id=>{if(!confirm('Deseja realmente excluir este produto?'))return;try{await api('/products/'+id,{method:'DELETE'});toast('Produto excluído');renderPage()}catch(e){toast(e.message)}};
window.advanceOrder=async(id,status)=>{try{await api(`/orders/${id}/status`,{method:'PATCH',body:JSON.stringify({status})});toast('Pedido atualizado');renderPage()}catch(e){toast(e.message)}};

// ═══════════ Validações e máscaras (espelham o servidor, que valida de novo) ═══════════
// <pure>
const onlyDigits = s => String(s||'').replace(/\D/g,'');
function cpfOk(v){
  const d = onlyDigits(v); if(d.length!==11 || /^(\d)\1+$/.test(d)) return false;
  for(const n of [9,10]){ let t=0; for(let i=0;i<n;i++) t += +d[i]*(n+1-i); if((t*10)%11%10 !== +d[n]) return false; }
  return true;
}
function cnpjOk(v){   // aceita o CNPJ numérico e o alfanumérico (em vigor desde jul/2026): valor = código ASCII - 48, módulo 11
  const c = String(v||'').replace(/[^0-9A-Za-z]/g,'').toUpperCase();
  if(!/^[0-9A-Z]{12}[0-9]{2}$/.test(c) || /^(.)\1+$/.test(c)) return false;
  const dv = (s,w) => { let t=0; for(let i=0;i<w.length;i++) t += (s.charCodeAt(i)-48)*w[i]; const r=t%11; return r<2?0:11-r; };
  const w1=[5,4,3,2,9,8,7,6,5,4,3,2], w2=[6,...w1];
  const d1=dv(c.slice(0,12),w1), d2=dv(c.slice(0,12)+d1,w2);
  return c.slice(12) === ''+d1+d2;
}
function cepOk(v){ const d=onlyDigits(v); return d.length===8 && d!=='00000000'; }
function applyPattern(raw,pattern){ let out='',i=0; for(const ch of pattern){ if(i>=raw.length) break; if(ch==='#') out+=raw[i++]; else out+=ch; } return out; }
const MASKS = {
  cpf:  v => applyPattern(onlyDigits(v).slice(0,11),'###.###.###-##'),
  cnpj: v => applyPattern(String(v||'').replace(/[^0-9A-Za-z]/g,'').toUpperCase().slice(0,14),'##.###.###/####-##'),
  cep:  v => applyPattern(onlyDigits(v).slice(0,8),'#####-###'),
  phone:v => { const d=onlyDigits(v).slice(0,11); return applyPattern(d, d.length>10?'(##) #####-####':'(##) ####-####'); }
};
// </pure>

// ═══════════ Cadastro de estabelecimento ═══════════
const UFS = 'AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO'.split(' ');
const SIGNUP_FIELDS = [
  {sec:'Estabelecimento'},
  {n:'name',l:'Nome do restaurante',t:'text',req:1,full:1,ac:'organization'},
  {n:'cnpj',l:'CNPJ',t:'text',req:1,ph:'00.000.000/0000-00',mask:'cnpj',full:1},
  {sec:'Responsável'},
  {n:'owner',l:'Nome do responsável',t:'text',req:1,ac:'name'},
  {n:'cpf',l:'CPF do responsável',t:'text',req:1,ph:'000.000.000-00',mask:'cpf',im:'numeric'},
  {n:'phone',l:'Telefone',t:'tel',ph:'(00) 00000-0000',mask:'phone',ac:'tel',im:'tel'},
  {sec:'Endereço'},
  {n:'cep',l:'CEP',t:'text',req:1,ph:'00000-000',mask:'cep',im:'numeric',ac:'postal-code'},
  {n:'street',l:'Rua / Avenida',t:'text',req:1,full:1,ac:'address-line1'},
  {n:'number',l:'Número',t:'text',req:1},
  {n:'complement',l:'Complemento',t:'text'},
  {n:'district',l:'Bairro',t:'text'},
  {n:'city',l:'Cidade',t:'text',req:1},
  {n:'state',l:'UF',t:'select',req:1},
  {sec:'Acesso ao sistema'},
  {n:'email',l:'E-mail de acesso',t:'email',req:1,full:1,ac:'email'},
  {n:'password',l:'Senha (mínimo 8 caracteres)',t:'password',req:1,ac:'new-password'},
  {n:'password2',l:'Confirmar senha',t:'password',req:1,ac:'new-password'}
];
const FIELD_RULES = {
  name:v=>v.trim().length<2?'Informe o nome do restaurante.':'',
  cnpj:v=>!v.trim()?'Informe o CNPJ.':cnpjOk(v)?'':'CNPJ inválido. Confira os números.',
  owner:v=>v.trim().length<2?'Informe o nome do responsável.':'',
  cpf:v=>!v.trim()?'Informe o CPF.':cpfOk(v)?'':'CPF inválido. Confira os números.',
  cep:v=>!v.trim()?'Informe o CEP.':cepOk(v)?'':'CEP inválido.',
  street:v=>v.trim().length<2?'Informe a rua ou avenida.':'',
  number:v=>!v.trim()?'Informe o número (ou S/N).':'',
  city:v=>v.trim().length<2?'Informe a cidade.':'',
  state:v=>!v?'Selecione a UF.':'',
  email:v=>!v.trim()?'Informe o e-mail.':/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(v.trim())?'':'E-mail inválido.',
  password:v=>v.length<8?'Use no mínimo 8 caracteres.':'',
  password2:v=>v!==formValue('password')?'As senhas não coincidem.':''
};
const formEl = n => document.querySelector(`#signupFields [name="${n}"]`);
const formValue = n => formEl(n)?.value || '';
function setFieldError(n,msg){ const f=document.querySelector(`#signupFields .field[data-f="${n}"]`); if(!f) return; f.classList.toggle('invalid',!!msg); f.querySelector('.field-error').textContent=msg||''; }
function validateField(n){ const r=FIELD_RULES[n]; if(!r) return true; const m=r(formValue(n)); setFieldError(n,m); return !m; }
function validateSignup(){ let first=null; for(const f of SIGNUP_FIELDS){ if(f.n && !validateField(f.n) && !first) first=f.n; } return first; }

let cepSeq = 0;
async function lookupCepFill(){
  const cep = onlyDigits(formValue('cep')); if(cep.length!==8) return;
  if(!cepOk(cep)){ setFieldError('cep','CEP inválido.'); return; }
  const seq = ++cepSeq; setFieldError('cep','');
  const ctl = new AbortController(), timer = setTimeout(()=>ctl.abort(), 4000);
  try{
    const d = await (await fetch(`https://viacep.com.br/ws/${cep}/json/`,{signal:ctl.signal})).json();
    if(seq!==cepSeq) return;
    if(d.erro){ setFieldError('cep','CEP não encontrado.'); return; }
    const put=(n,v)=>{ if(v && formEl(n)) formEl(n).value=v; };
    put('street',d.logradouro); put('district',d.bairro); put('city',d.localidade); put('state',d.uf);
    ['street','city','state'].forEach(n=>formValue(n)&&setFieldError(n,''));
    formEl('number').focus();
  }catch{ if(seq===cepSeq) toast('Não foi possível consultar o CEP agora. Preencha o endereço manualmente.'); }
  finally{ clearTimeout(timer); }
}

function openSignup(){
  $('#signupTitle').textContent = 'Cadastrar estabelecimento'; $('#signupError').textContent = '';
  $('#signupFields').innerHTML = SIGNUP_FIELDS.map(f=>{
    if(f.sec) return `<h4 class="form-section">${f.sec}</h4>`;
    const common = `name="${f.n}" autocomplete="${f.ac||'off'}" ${f.ph?`placeholder="${f.ph}"`:''} ${f.im?`inputmode="${f.im}"`:''}`;
    const input = f.t==='select' ? `<select ${common}><option value="">Selecione</option>${UFS.map(u=>`<option>${u}</option>`).join('')}</select>` : `<input type="${f.t}" ${common}>`;
    return `<div class="field ${f.full?'full-span':''}" data-f="${f.n}"><label>${f.l}${f.req?' *':''}</label>${input}<span class="field-error"></span></div>`;
  }).join('');
  SIGNUP_FIELDS.forEach(f=>{
    if(!f.n) return; const el=formEl(f.n);
    if(f.mask) el.addEventListener('input',()=>{ el.value=MASKS[f.mask](el.value); if(f.n==='cep') lookupCepFill(); else if(el.closest('.field').classList.contains('invalid')) validateField(f.n); });
    else el.addEventListener('input',()=>{ if(el.closest('.field').classList.contains('invalid')) validateField(f.n); });
    if(FIELD_RULES[f.n]) el.addEventListener('blur',()=>{ if(el.value || el.closest('.field').classList.contains('invalid')) validateField(f.n); });
  });
  $('#signupModal').classList.remove('hidden'); formEl('name').focus();
}
$('#signupClose').onclick = $('#signupCancel').onclick = () => $('#signupModal').classList.add('hidden');
$('#signupForm').addEventListener('submit', async e => {
  e.preventDefault(); $('#signupError').textContent='';
  const first = validateSignup(); if(first){ formEl(first).focus(); return; }
  const d = Object.fromEntries(new FormData(e.target).entries()); delete d.password2;
  const btn = $('#signupSubmit'); setBusy(btn,true,'Enviando…');
  try{
    const r = await api('/register',{method:'POST',body:JSON.stringify(d)});
    $('#signupModal').classList.add('hidden'); e.target.reset();
    $('#verifyModal h3').textContent='Cadastro enviado';
    $('#verifyBody').innerHTML = `<div class="success-box"><div class="big">✓</div><h3>Cadastro enviado!</h3><p class="muted">${esc(r.message)}</p><button type="button" class="primary full" id="verifyDone">Entendi</button></div>`;
    $('#verifyDone').onclick = closeVerify; $('#verifyModal').classList.remove('hidden');
  }catch(err){
    const keys = Object.keys(err.fields||{});
    keys.forEach(k=>setFieldError(k,err.fields[k]));
    if(keys.length && formEl(keys[0])) formEl(keys[0]).focus();
    $('#signupError').textContent = err.message;
  }finally{ setBusy(btn,false); }
});

// ═══════════ Confirmação do e-mail por código ═══════════
let verifyCtx = {email:'', timer:null};
function stopVerifyTimer(){ clearInterval(verifyCtx.timer); verifyCtx.timer=null; }
function closeVerify(){ stopVerifyTimer(); $('#verifyModal').classList.add('hidden'); }
function startCooldown(sec){
  stopVerifyTimer(); const b=$('#verifyResend'); if(!b) return;
  let left=sec; const tick=()=>{ if(!$('#verifyResend')){ stopVerifyTimer(); return; } b.disabled=left>0; b.textContent=left>0?`Reenviar em ${left}s`:'Reenviar código'; left--; if(left<-1) stopVerifyTimer(); };
  tick(); if(sec>0) verifyCtx.timer=setInterval(tick,1000);
}
function openVerify(email,{notice='',devCode='',sentNow=false,cooldown=0}={}){
  verifyCtx.email = email;
  $('#verifyBody').innerHTML = `${notice?`<div class="notice">${esc(notice)}</div>`:''}
    <p class="muted" style="margin-top:0">${sentNow?'Enviamos um código de 6 dígitos para':'Digite o código de 6 dígitos enviado para'} <b>${esc(email)}</b>. Ele vale por 15 minutos.</p>
    <div id="verifyDev">${devCode?`<div class="notice ok">Modo de teste (sem provedor de e-mail configurado): código <b>${esc(devCode)}</b></div>`:''}</div>
    <form id="verifyForm" novalidate><div class="field"><label>Código de confirmação</label><input id="verifyCode" class="code-input" inputmode="numeric" autocomplete="one-time-code" maxlength="6" placeholder="000000"><span class="field-error" id="verifyError"></span></div>
    <div class="modal-actions"><button type="button" id="verifyResend" class="secondary">Reenviar código</button><button class="primary" id="verifySubmit">Confirmar</button></div></form>`;
  $('#verifyCode').addEventListener('input',e=>{ e.target.value=onlyDigits(e.target.value).slice(0,6); });
  $('#verifyResend').onclick = async () => {
    $('#verifyError').textContent=''; $('#verifyResend').disabled=true;
    try{
      const r = await api('/register/resend',{method:'POST',body:JSON.stringify({email:verifyCtx.email})});
      toast(r.message); if(r.dev_code) $('#verifyDev').innerHTML=`<div class="notice ok">Modo de teste: código <b>${esc(r.dev_code)}</b></div>`;
      startCooldown(60);
    }catch(err){ $('#verifyError').textContent=err.message; const m=/(\d+)s/.exec(err.message); startCooldown(m?+m[1]:5); }
  };
  $('#verifyForm').addEventListener('submit', async e => {
    e.preventDefault(); $('#verifyError').textContent='';
    const code = onlyDigits($('#verifyCode').value);
    if(code.length!==6){ $('#verifyError').textContent='Digite os 6 dígitos do código.'; return; }
    const btn=$('#verifySubmit'); setBusy(btn,true,'Confirmando…');
    try{
      const r = await api('/register/verify',{method:'POST',body:JSON.stringify({email:verifyCtx.email,code})});
      stopVerifyTimer();
      $('#verifyBody').innerHTML = `<div class="success-box"><div class="big">✓</div><h3>E-mail confirmado!</h3><p class="muted">${esc(r.message)}<br>Você receberá um e-mail quando o MenuFlow aprovar o cadastro.</p><button type="button" class="primary full" id="verifyDone">Entendi</button></div>`;
      $('#verifyDone').onclick = closeVerify;
    }catch(err){ $('#verifyError').textContent=err.message; setBusy(btn,false); $('#verifyCode').focus(); }
  });
  $('#verifyModal').classList.remove('hidden'); startCooldown(cooldown); $('#verifyCode').focus();
}
$('#verifyClose').onclick = closeVerify;

// ═══════════ Diálogo genérico ═══════════
function openDialog({title,body,actions=[]}){
  $('#dialogTitle').textContent=title; $('#dialogBody').innerHTML=body;
  const box=$('#dialogActions'); box.innerHTML='';
  actions.forEach(a=>{ const b=document.createElement('button'); b.type='button'; b.className=a.cls||'secondary'; b.textContent=a.label; b.onclick=()=>a.run?a.run(b):closeDialog(); box.appendChild(b); });
  $('#dialog').classList.remove('hidden');
}
function closeDialog(){ $('#dialog').classList.add('hidden'); }
$('#dialogClose').onclick = closeDialog;
document.addEventListener('keydown',e=>{ if(e.key!=='Escape') return; closeDialog(); $('#signupModal').classList.add('hidden'); closeModal(); if(!$('#verifyModal').classList.contains('hidden')) closeVerify(); });

// ═══════════ Painel do administrador geral ═══════════
let pf = {list:[], filter:'Todos', q:'', loaded:false};
const PF_TABS = [['Todos','Todos'],['Pendente','Pendentes'],['Aprovado','Aprovados'],['Suspenso','Suspensos'],['Rejeitado','Rejeitados'],['Aguardando e-mail','Aguardando e-mail']];
const PF_EMPTY = {Todos:'Nenhum estabelecimento cadastrado ainda.',Pendente:'Nenhum cadastro aguardando aprovação. 🎉',Aprovado:'Nenhum estabelecimento aprovado.',Suspenso:'Nenhum estabelecimento suspenso.',Rejeitado:'Nenhum cadastro rejeitado.','Aguardando e-mail':'Nenhum cadastro aguardando confirmação de e-mail.'};
const pillClass = s => ({Pendente:'pending',Aprovado:'ok',Suspenso:'off',Rejeitado:'off','Aguardando e-mail':'info'}[s]||'');
const fmtDate = s => s ? new Date(s+'Z').toLocaleString('pt-BR',{dateStyle:'short',timeStyle:'short'}) : '—';
const pfCount = s => s==='Todos' ? pf.list.length : pf.list.filter(r=>r.status===s).length;

async function renderPlatform(){
  const c=$('#platformContent');
  if(!pf.loaded) c.innerHTML='<div class="empty">Carregando…</div>';
  try{ pf.list = await api('/platform/restaurants'); }
  catch(e){ c.innerHTML=`<div class="panel">Erro ao carregar: ${esc(e.message)}</div>`; return; }
  if(!pf.loaded){ pf.loaded=true; pf.filter = pfCount('Pendente') ? 'Pendente' : 'Todos'; buildPlatformShell(); }
  drawPlatform();
}
function buildPlatformShell(){
  $('#platformContent').innerHTML = `<div class="pf-head"><div><h2>Administração MenuFlow</h2><p>Aprove, rejeite ou suspenda estabelecimentos. Cada restaurante só enxerga os próprios dados.</p></div><button type="button" class="secondary" id="pfRefresh">↻ Atualizar</button></div>
    <div id="pfStats" class="stats five"></div>
    <div class="toolbar"><div class="chips" id="pfTabs"></div><input id="pfSearch" class="search" placeholder="⌕  Buscar nome, e-mail ou CNPJ"></div>
    <div class="table-panel scroll" id="pfTable"></div>`;
  $('#pfSearch').oninput = e => { pf.q=e.target.value; drawPlatformTable(); };
  $('#pfRefresh').onclick = async () => { await renderPlatform(); toast('Lista atualizada'); };
}
document.addEventListener('click',e=>{ const b=e.target.closest('[data-pf]'); if(b){ pf.filter=b.dataset.pf; drawPlatform(); } });
document.addEventListener('keydown',e=>{ if((e.key==='Enter'||e.key===' ') && e.target.matches?.('.stat-card[data-pf]')){ e.preventDefault(); e.target.click(); } });
function drawPlatform(){
  const stat=(label,key,icon,extra='')=>`<div class="stat-card clickable ${pf.filter===key?'active':''} ${extra}" data-pf="${key}" role="button" tabindex="0"><div class="stat-head">${label}<span class="stat-icon">${icon}</span></div><div class="stat-value">${pfCount(key)}</div></div>`;
  $('#pfStats').innerHTML = stat('Aguardando aprovação','Pendente','◷',pfCount('Pendente')?'attention':'')+stat('Aprovados','Aprovado','✓')+stat('Suspensos','Suspenso','⏸')+stat('Rejeitados','Rejeitado','✕')+stat('Total de cadastros','Todos','▦');
  $('#pfTabs').innerHTML = PF_TABS.map(([k,l])=>`<button type="button" class="chip ${pf.filter===k?'active':''}" data-pf="${k}">${l}<small>${pfCount(k)}</small></button>`).join('');
  drawPlatformTable();
}
function pfRowActions(r){
  const b=(cls,label,st)=>`<button type="button" class="secondary ${cls}" onclick="pfAct(${r.id},'${st}')">${label}</button>`;
  const acts = {Pendente:b('approve','Aprovar','Aprovado')+b('danger','Rejeitar','Rejeitado'), Aprovado:b('warn','Suspender','Suspenso'), Suspenso:b('approve','Reativar','Aprovado'), Rejeitado:b('','Reabrir análise','Pendente')+b('approve','Aprovar','Aprovado')}[r.status]||'';
  return `<div class="row-actions">${acts}<button type="button" class="secondary" onclick="pfDetails(${r.id})">Detalhes</button></div>`;
}
function drawPlatformTable(){
  const q=pf.q.trim().toLowerCase(), qa=q.replace(/[^0-9a-z]/g,'');
  const order={Pendente:0,Suspenso:1,Aprovado:2,Rejeitado:3,'Aguardando e-mail':4};
  const list = pf.list.filter(r=>(pf.filter==='Todos'||r.status===pf.filter) && (!q || [r.name,r.owner,r.email,r.city].some(x=>(x||'').toLowerCase().includes(q)) || (qa && (r.cnpj||'').replace(/[^0-9A-Za-z]/g,'').toLowerCase().includes(qa))))
    .sort((a,b)=> pf.filter==='Pendente' ? a.id-b.id : (order[a.status]-order[b.status]) || (b.id-a.id));   // fila: mais antigos primeiro
  $('#pfTable').innerHTML = `<div class="table-top"><h3>${pf.filter==='Todos'?'Estabelecimentos':PF_TABS.find(t=>t[0]===pf.filter)[1]}</h3><small>${list.length} resultado(s)</small></div>
    <table><thead><tr><th>ESTABELECIMENTO</th><th>RESPONSÁVEL</th><th>CNPJ</th><th>CADASTRO</th><th>STATUS</th><th>AÇÕES</th></tr></thead><tbody>${list.map(r=>`<tr>
      <td><b>${esc(r.name)}</b><small class="sub">${esc([r.city,r.state].filter(Boolean).join('/')||'—')}</small></td>
      <td>${esc(r.owner)}<small class="sub">${esc(r.email)}${r.email_verified?'':' · não confirmado'}</small></td>
      <td>${esc(r.cnpj||'—')}</td><td>${esc(fmtDate(r.created_at))}</td>
      <td><span class="pill ${pillClass(r.status)}">${esc(r.status)}</span>${r.review_note?`<small class="sub">${esc(r.review_note)}</small>`:''}</td>
      <td>${pfRowActions(r)}</td></tr>`).join('')}</tbody></table>${list.length?'':`<div class="empty">${q?'Nada encontrado para esta busca.':PF_EMPTY[pf.filter]}</div>`}`;
}
window.pfDetails = id => {
  const r=pf.list.find(x=>x.id===id); if(!r) return;
  const row=(k,v)=>`<dt>${k}</dt><dd>${v||'—'}</dd>`;
  openDialog({title:r.name, body:`<dl class="detail-list">${row('Status',`<span class="pill ${pillClass(r.status)}">${esc(r.status)}</span>`)}${row('CNPJ',esc(r.cnpj))}${row('Responsável',esc(r.owner))}${row('CPF do responsável',esc(r.cpf_masked))}
    ${row('E-mail',esc(r.email)+(r.email_verified?' <span class="pill ok">confirmado</span>':' <span class="pill info">não confirmado</span>'))}${row('Telefone',esc(r.phone))}${row('Endereço',esc(r.address))}${row('Cadastro em',esc(fmtDate(r.created_at)))}${row('Última análise',r.reviewed_at?esc(fmtDate(r.reviewed_at)):'')}${row('Observação',esc(r.review_note))}</dl>`,
    actions:[{label:'Fechar'}]});
};
window.pfAct = (id,status) => {
  const r=pf.list.find(x=>x.id===id); if(!r) return;
  const verb = status==='Aprovado' ? (r.status==='Suspenso'?'Reativar':'Aprovar') : {Rejeitado:'Rejeitar',Suspenso:'Suspender',Pendente:'Reabrir análise'}[status];
  const needNote = status==='Rejeitado', askNote = status==='Rejeitado' || status==='Suspenso';
  const msg = {Aprovado:'O responsável será avisado por e-mail e poderá entrar no sistema.',Pendente:'O cadastro volta para a fila de análise.',Suspenso:'O acesso é bloqueado imediatamente, inclusive para quem já está logado.',Rejeitado:'O responsável não poderá entrar no sistema.'}[status];
  openDialog({title:`${verb} estabelecimento?`,
    body:`<p style="margin-top:0"><b>${esc(r.name)}</b><br><small class="muted">${esc(r.cnpj||'')} · ${esc(r.email)}</small></p><p>${msg}</p>
      ${askNote?`<div class="field"><label>${needNote?'Motivo da rejeição *':'Motivo (opcional)'}</label><textarea id="pfNote" maxlength="500" placeholder="Será enviado por e-mail ao responsável"></textarea><span class="field-error" id="pfNoteErr"></span></div>`:''}`,
    actions:[{label:'Cancelar'},{label:verb,cls:status==='Aprovado'?'primary':status==='Pendente'?'secondary':'primary',run:async btn=>{
      const note=(document.getElementById('pfNote')?.value||'').trim();
      if(needNote && note.length<3){ document.getElementById('pfNoteErr').textContent='Informe o motivo da rejeição.'; return; }
      setBusy(btn,true,'Salvando…');
      try{ await api(`/platform/restaurants/${id}`,{method:'PATCH',body:JSON.stringify({status,note})}); closeDialog(); toast(`${r.name}: ${status.toLowerCase()}`); await renderPlatform(); }
      catch(e){ setBusy(btn,false); toast(e.message); }
    }}]});
};
window.openSignup = openSignup;
