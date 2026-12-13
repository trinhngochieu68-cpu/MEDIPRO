import { useCallback, useEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';

const sections = {
  doctors: {
    title: 'Tài khoản bác sĩ', nav: 'Quản lý bác sĩ', unit: 'bác sĩ', add: 'Thêm bác sĩ',
    search: 'Tìm bác sĩ theo tên hoặc email',
    headings: ['ID', 'Họ tên', 'Vị trí', 'Email đăng nhập', 'Chuyên khoa', 'Thao tác'],
  },
  departments: {
    title: 'Khoa/phòng', nav: 'Khoa/phòng', unit: 'khoa/phòng', add: 'Thêm khoa/phòng',
    search: 'Tìm khoa/phòng',
    headings: ['Khoa/phòng', 'Nhân sự đang hoạt động', 'Thao tác'],
  },
  patients: {
    title: 'Tài khoản bệnh nhân', nav: 'Quản lý bệnh nhân', unit: 'tài khoản',
    search: 'Tìm theo tên, email hoặc số điện thoại',
    headings: ['ID', 'Họ tên', 'Email đăng nhập', 'Số điện thoại', 'Thao tác'],
  },
  appointments: {
    title: 'Lịch hẹn của tôi', nav: 'Lịch hẹn', unit: 'lịch hẹn',
    search: 'Tìm theo tên bệnh nhân',
    headings: ['Ngày và giờ', 'Bệnh nhân', 'Lý do khám', 'Trạng thái', 'Thao tác'],
  },
  examinations: {
    title: 'Danh sách khám bệnh', nav: 'Khám bệnh',
    description: 'Lịch hẹn đã xác nhận',
    search: 'Tìm bệnh nhân theo tên hoặc mã',
    headings: ['ID', 'Bệnh nhân', 'Ngày hẹn', 'Giờ hẹn', 'Triệu chứng', 'Thao tác'],
    empty: 'Chưa có lịch hẹn đã xác nhận cần khám.',
  },
};

const staffPositions = {
  doctor: 'Bác sĩ',
  nurse: 'Y tá',
  nursing_staff: 'Điều dưỡng',
};

const iconPaths = {
  doctors: 'M8 3v5a4 4 0 0 0 8 0V3m-8 0H6m10 0h2m-6 9v3a4 4 0 0 0 8 0v-1m2-2a2 2 0 1 1-4 0 2 2 0 1 1 4 0Z',
  patients: 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M13 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0Zm9 14v-2a4 4 0 0 0-3-4m-2-12a4 4 0 0 1 0 8',
  departments: 'M4 21h16M6 21V5a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v16m-8 0v-4h4v4m-2-14v6m-3-3h6',
  appointments: 'M7 3v4m10-4v4M4 10h16M6 5h12a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2Z',
  examinations: 'M8 3v4a4 4 0 0 0 8 0V3h-2m-6 0H6m6 8v5a4 4 0 0 0 8 0v-2m2-2a2 2 0 1 1-4 0 2 2 0 1 1 4 0Z',
  clock: 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0ZM12 7v5l3 2',
  search: 'M15.5 15.5 21 21M17 10.5a6.5 6.5 0 1 1-13 0 6.5 6.5 0 1 1 13 0Z',
  view: 'M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6-10-6-10-6Zm12.5 0a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0Z',
  logout: 'M10 16l4-4-4-4m4 4H3m9-8h6a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-6',
  plus: 'M12 5v14M5 12h14',
  refresh: 'M20 11a8 8 0 1 0-2 6m2-12v6h-6',
  edit: 'M13.5 6.5l4 4M4 20l4.3-1 11-11a2.8 2.8 0 0 0-4-4l-11 11L4 20Z',
  trash: 'M4 7h16M9 7V4h6v3m3 0-1 13H7L6 7m4 4v5m4-5v5',
  lock: 'M7 10V7a5 5 0 0 1 10 0v3M5 10h14v11H5z',
  unlock: 'M7 10V7a5 5 0 0 1 9-3m-11 6h14v11H5z',
  user: 'M4 21a8 8 0 0 1 16 0M16 8a4 4 0 1 1-8 0 4 4 0 1 1 8 0Z',
};

function Icon({ name }) {
  return (
    <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor"
      strokeWidth="1.75" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d={iconPaths[name]} />
    </svg>
  );
}

function IconButton({ icon, label, className = '', ...props }) {
  return (
    <button type="button" className={'icon-button ' + className} title={label} aria-label={label} {...props}>
      <Icon name={icon} />
    </button>
  );
}

const statuses = {
  'Chờ xác nhận': 'pending',
  'Đã xác nhận': 'confirmed',
  'Đã hủy': 'cancelled',
  'Đã khám': 'completed',
};

async function api(route, { method = 'GET', data, signal } = {}) {
  const response = await fetch('/api/staff/' + route, {
    method, signal, credentials: 'same-origin',
    ...(data && { headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) }),
  });
  const body = await response.json();
  if (!response.ok) {
    const error = new Error(body.message || 'Không thể kết nối máy chủ.');
    error.status = response.status;
    throw error;
  }
  return body;
}

function formValues(event) {
  return Object.fromEntries(new FormData(event.currentTarget));
}

function Brand({ sidebar = false }) {
  return (
    <div className="brand">
      <span className="mark" aria-hidden="true">+</span>
      <span>MEDIPRO{sidebar && <small>Cổng nhân viên</small>}</span>
    </div>
  );
}

function Login({ resettingSession, sessionError, onLogin }) {
  const [visible, setVisible] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);

  async function submit(event) {
    event.preventDefault();
    if (resettingSession || busy) return;
    const data = formValues(event);
    setError('');
    setBusy(true);
    try {
      const result = await api('login', { method: 'POST', data });
      onLogin(result.account);
    } catch (failure) {
      setError(failure.message);
    } finally {
      setBusy(false);
    }
  }

  const message = error ?? sessionError;
  return (
    <main className="sign-in">
      <section className="sign-card" aria-labelledby="login-title">
        <Brand />
        <h1 id="login-title">Cổng nhân viên</h1>
        <form onSubmit={submit}>
          <label>Email<input name="email" type="email" autoComplete="username" required maxLength={254} /></label>
          <div className="password-field">
            <label htmlFor="login-password">Mật khẩu</label>
            <div className="password-controls">
              <input id="login-password" name="password" type={visible ? 'text' : 'password'}
                autoComplete="current-password" spellCheck={false} autoCapitalize="none" required maxLength={128} />
              <button type="button" className="password-toggle" aria-controls="login-password"
                aria-label={visible ? 'Ẩn mật khẩu' : 'Hiện mật khẩu'}
                onClick={() => setVisible(current => !current)}>
                <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor"
                  strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                  <path d="M2 12s3.6-6 10-6 10 6 10 6-3.6 6-10 6-10-6-10-6Z" />
                  <circle cx="12" cy="12" r="2.5" />
                  {visible && <path d="m3 3 18 18" />}
                </svg>
              </button>
            </div>
          </div>
          {message && <p className="error" role="alert">{message}</p>}
          <button className="primary" type="submit" disabled={resettingSession || busy}>Đăng nhập</button>
        </form>
      </section>
    </main>
  );
}

function Field({ label, name, type = 'text', choices, maxLength = 500, ...props }) {
  return (
    <label>{label}
      {choices ? (
        <select name={name} {...props}>
          {choices.map(([value, text]) => <option key={value} value={value}>{text}</option>)}
        </select>
      ) : type === 'textarea' ? (
        <textarea name={name} maxLength={maxLength} {...props} />
      ) : (
        <input name={name} type={type} maxLength={maxLength} {...props} />
      )}
    </label>
  );
}

function Editor({ editor, onClose, onSaved }) {
  const dialog = useRef(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    const modal = dialog.current;
    modal.showModal();
    return () => modal.close();
  }, []);

  async function submit(event) {
    event.preventDefault();
    if (busy) return;
    const data = formValues(event);
    setBusy(true);
    setError('');
    try {
      await onSaved(await editor.save(data));
    } catch (failure) {
      setError(failure.message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <dialog ref={dialog} aria-labelledby="editor-title" onCancel={event => {
      event.preventDefault();
      if (!busy) onClose();
    }}>
      <form onSubmit={editor.save ? submit : undefined}>
        <h2 id="editor-title">{editor.title}</h2>
        <div className="editor-fields">{editor.fields}</div>
        {error && <p className="error" role="alert">{error}</p>}
        <div className="actions dialog-actions">
          <button type="button" onClick={onClose} disabled={busy}>{editor.save ? 'Quay lại' : 'Đóng'}</button>
          {editor.save && (
            <button type="submit" className={editor.destructive ? 'danger-fill' : 'primary'} disabled={busy}>
              {editor.label ?? 'Lưu'}
            </button>
          )}
        </div>
      </form>
    </dialog>
  );
}

function doctorFields(item, departments) {
  const choices = [['', 'Chọn khoa/phòng'], ...departments.map(department => [department.id, department.name])];
  return (
    <>
      <Field label="Họ và tên" name="fullName" defaultValue={item?.fullName} required maxLength={100} />
      <Field label="Vị trí" name="position" defaultValue={item?.position ?? 'doctor'}
        choices={Object.entries(staffPositions)} required />
      <Field label="Khoa/phòng" name="departmentId" defaultValue={item?.departmentId ?? ''} choices={choices} required />
      <Field label="Học vị" name="degree" defaultValue={item?.degree} maxLength={100} />
      <Field label="Kinh nghiệm" name="experience" defaultValue={item?.experience} maxLength={100} />
      <Field label="Nơi công tác" name="hospital" defaultValue={item?.hospital ?? 'Bệnh viện MEDIPRO'} required maxLength={150} />
      <Field label="Email đăng nhập" name="email" type="email" defaultValue={item?.email ?? ''}
        required={Boolean(item?.email)} maxLength={254} autoComplete="off" />
      <Field label={item?.email ? 'Mật khẩu mới (nếu cần đổi)' : 'Mật khẩu đăng nhập'} name="password"
        type="password" minLength={8} maxLength={128} autoComplete="new-password" />
      {!item?.email && <p className="field-hint">Có thể để trống cả email và mật khẩu để cấp tài khoản sau.</p>}
    </>
  );
}

function Filters({ section, departments, filter, onChange }) {
  if (section !== 'doctors' && section !== 'appointments') return null;
  return (
    <div className="filters" onChange={event => onChange({ ...filter, [event.target.name]: event.target.value })}>
      {section === 'doctors' && (
        <Field label="Khoa/phòng" name="department" defaultValue={filter.department ?? ''}
          choices={[[ '', 'Tất cả' ], ...departments.map(item => [item.id, item.name])]} />
      )}
      {section === 'appointments' && (
        <>
          <Field label="Trạng thái" name="status" defaultValue={filter.status ?? ''}
            choices={[[ '', 'Tất cả' ], ...Object.keys(statuses).map(status => [status, status])]} />
          <Field label="Ngày khám" name="date" type="date" defaultValue={filter.date} />
        </>
      )}
    </div>
  );
}

function Details({ title, subtitle }) {
  return <><strong>{title}</strong>{subtitle && <span className="secondary">{subtitle}</span>}</>;
}

function CatalogRow({ section, item, doctors, onEdit, onDelete, onToggleLock }) {
  const isDoctor = section === 'doctors';
  return (
    <tr>
      {isDoctor ? (
        <>
          <td className="row-id">{item.id}</td>
          <td><Details title={item.fullName} subtitle={[item.degree, item.hospital].filter(Boolean).join(' · ')} /></td>
          <td>{staffPositions[item.position ?? 'doctor']}</td>
          <td>
            {item.email || 'Chưa cấp tài khoản'}
            {Boolean(item.accountLocked) && <div className="account-state"><span className="status cancelled">Đã khóa</span></div>}
          </td>
          <td><span className="specialty-tag">{item.department}</span></td>
        </>
      ) : (
        <>
          <td><Details title={item.name} /></td>
          <td>{doctors.filter(doctor => doctor.departmentId === item.id).length}</td>
        </>
      )}
      <td><div className="actions">
        <IconButton icon="edit" label="Sửa" onClick={() => onEdit(item)} />
        {isDoctor ? item.email && (
          <IconButton icon={item.accountLocked ? 'unlock' : 'lock'} label={item.accountLocked ? 'Mở khóa' : 'Khóa tài khoản'}
            className={item.accountLocked ? '' : 'danger'} onClick={() => onToggleLock(item)} />
        ) : <IconButton icon="trash" label="Xóa" className="danger" onClick={() => onDelete(item)} />}
      </div></td>
    </tr>
  );
}

function PatientRow({ item, onView, onDelete }) {
  return (
    <tr>
      <td className="row-id">{item.id}</td>
      <td><strong>{item.fullName}</strong></td>
      <td>{item.email}</td>
      <td>{item.phone}</td>
      <td><div className="actions">
        <IconButton icon="view" label="Xem thông tin bệnh nhân" onClick={() => onView(item)} />
        <IconButton icon="trash" label="Xóa vĩnh viễn" className="danger" onClick={() => onDelete(item)} />
      </div></td>
    </tr>
  );
}

function AppointmentRow({ item, onAction }) {
  const badge = statuses[item.status];
  const canConfirm = item.upcoming && badge === 'pending';
  const canCancel = item.upcoming && ['pending', 'confirmed'].includes(badge);
  const canRecord = Boolean(item.canCreateMedicalRecord);
  const hasRecord = Boolean(item.hasMedicalRecord);
  return (
    <tr>
      <td><Details title={item.date.split('-').reverse().join('/')} subtitle={item.time} /></td>
      <td>{item.patientName}</td>
      <td>{item.reason}</td>
      <td>
        <span className={'status ' + (badge ?? '')}>{item.status}</span>
        {item.cancellationReason && <p className="secondary reason">Lý do hủy: {item.cancellationReason}</p>}
      </td>
      <td><div className="actions">
        {canConfirm && <button type="button" className="primary" onClick={() => onAction(item, 'confirm')}>Xác nhận</button>}
        {canRecord && <button type="button" className="primary" onClick={() => onAction(item, 'record')}>Lập bệnh án</button>}
        {hasRecord && <button type="button" onClick={() => onAction(item, 'view')}>Xem bệnh án</button>}
        {canCancel && <button type="button" className="danger" onClick={() => onAction(item, 'cancel')}>Hủy lịch</button>}
        {!canConfirm && !canCancel && !canRecord && !hasRecord && '—'}
      </div></td>
    </tr>
  );
}

const noShowHint = 'Có thể đánh dấu không đến khám từ giờ hẹn đến hết ngày hẹn.';

function ExaminationRow({ item, now, onAction }) {
  const startsAt = Date.parse(`${item.date}T${item.time}:00+07:00`);
  const nextDay = Date.parse(`${item.date}T00:00:00+07:00`) + 86_400_000;
  const canMarkNoShow = now >= startsAt && now < nextDay;
  return (
    <tr>
      <td className="row-id">#{item.id}</td>
      <td>
        <div className="exam-patient">
          <span className="exam-avatar"><Icon name="user" /></span>
          <div><Details title={item.patientName} subtitle={'Mã bệnh nhân #' + item.patientId} /></div>
        </div>
      </td>
      <td className="exam-date">{item.date}</td>
      <td><span className="exam-time"><Icon name="clock" />{item.time}</span></td>
      <td className="exam-reason">{item.reason || '—'}</td>
      <td>
        <div className="actions exam-actions">
          <button type="button" className="exam-action" onClick={() => onAction(item, 'record')}>
            <Icon name="examinations" />Lập bệnh án
          </button>
          <span title={canMarkNoShow ? undefined : noShowHint}>
            <button type="button" className="danger no-show-action" disabled={!canMarkNoShow}
              onClick={() => onAction(item, 'no_show')}>
              Không đến khám
            </button>
          </span>
        </div>
      </td>
    </tr>
  );
}

function DetailsContent({ route, request, loadingText, children }) {
  const [data, setData] = useState(null);
  const [error, setError] = useState('');
  useEffect(() => {
    const controller = new AbortController();
    request(route, { signal: controller.signal })
      .then(result => {
        if (!controller.signal.aborted) setData(result);
      })
      .catch(failure => {
        if (!controller.signal.aborted) setError(failure.message);
      });
    return () => controller.abort();
  }, [route, request]);

  if (error) return <p className="error" role="alert">{error}</p>;
  return data ? children(data) : <p role="status">{loadingText}</p>;
}

function matchesFilter(item, filter) {
  const name = item.fullName || item.patientName || item.name;
  const keyword = (filter.query ?? '').trim().toLocaleLowerCase('vi');
  const patientId = item.patientId == null ? '' : String(item.patientId);
  const matchesPatientId = patientId && patientId === keyword.replace(/^#/, '');
  return (matchesPatientId || [name, item.email, item.phone].some(value => value?.toLocaleLowerCase('vi').includes(keyword))) &&
    (!filter.department || String(item.departmentId) === filter.department) &&
    (!filter.status || item.status === filter.status) &&
    (!filter.date || item.date === filter.date);
}

function Section({ section, account, request, logoutError }) {
  const [state, setState] = useState(null);
  const [filter, setFilter] = useState({});
  const [loading, setLoading] = useState(true);
  const [notice, setNotice] = useState(null);
  const [editor, setEditor] = useState(null);
  const [now, setNow] = useState(Date.now);
  const activeLoad = useRef(null);
  const { title, unit, add, search, headings, description, empty } = sections[section];
  const admin = account.role === 'admin';
  const examining = section === 'examinations';
  const PanelTitle = examining ? 'h1' : 'h2';
  const count = state?.[section].length ?? 0;
  const data = state?.[section].filter(item => matchesFilter(item, filter)) ?? [];

  const load = useCallback(async feedback => {
    activeLoad.current?.abort();
    const controller = new AbortController();
    activeLoad.current = controller;
    setNotice(null);
    setLoading(true);
    try {
      const route = section === 'doctors' || section === 'departments' ? 'catalog' : section;
      const result = await request(route, { signal: controller.signal });
      if (!controller.signal.aborted) {
        setState(result);
        if (feedback) setNotice({ text: feedback });
      }
    } catch (error) {
      if (!controller.signal.aborted) setNotice({ text: error.message, error: true });
    } finally {
      if (!controller.signal.aborted) setLoading(false);
    }
  }, [request, section]);

  useEffect(() => {
    void load();
    return () => activeLoad.current?.abort();
  }, [load]);

  useEffect(() => {
    if (!examining) return;
    const timer = setInterval(() => setNow(Date.now()), 15_000);
    return () => clearInterval(timer);
  }, [examining]);

  function editCatalog(item) {
    if (section === 'doctors' && !state.departments.length) {
      setNotice({ text: 'Hãy thêm khoa/phòng trước khi thêm bác sĩ.', error: true });
      return;
    }
    const fields = section === 'departments'
      ? <Field label="Tên khoa/phòng" name="name" defaultValue={item?.name} required maxLength={100} />
      : doctorFields(item, state.departments);
    setEditor({
      title: item ? 'Sửa ' + unit : add,
      fields,
      async save(values) {
        const data = section === 'doctors' ? { ...values, departmentId: Number(values.departmentId) } : values;
        await request(section + (item ? '/' + item.id : ''), { method: item ? 'PATCH' : 'POST', data });
        return 'Đã lưu thông tin.';
      },
    });
  }

  function deleteDepartment(item) {
    setEditor({
      title: 'Xác nhận xóa', label: 'Xóa', destructive: true,
      fields: <p>Xóa {item.name} khỏi danh mục đang dùng?</p>,
      async save() {
        await request('departments/' + item.id, { method: 'DELETE' });
        return 'Đã xóa khỏi danh mục.';
      },
    });
  }

  function viewPatient(item) {
    setEditor({
      title: 'Thông tin bệnh nhân',
      fields: (
        <DetailsContent route={'patients/' + item.id} request={request} loadingText="Đang tải hồ sơ…">
          {({ patient }) => (
            <dl className="record-details">
              <dt>Họ và tên</dt><dd>{patient.fullName}</dd>
              <dt>Email đăng nhập</dt><dd>{patient.email}</dd>
              <dt>Số điện thoại</dt><dd>{patient.phone}</dd>
              <dt>Ngày sinh</dt><dd>{patient.dateOfBirth ? patient.dateOfBirth.split('-').reverse().join('/') : 'Chưa cập nhật'}</dd>
              <dt>Giới tính</dt><dd>{patient.gender || 'Chưa cập nhật'}</dd>
              <dt>Địa chỉ</dt><dd>{patient.address || 'Chưa cập nhật'}</dd>
            </dl>
          )}
        </DetailsContent>
      ),
    });
  }

  function deletePatient(item) {
    setEditor({
      title: 'Xóa vĩnh viễn tài khoản', label: 'Xóa vĩnh viễn', destructive: true,
      fields: (
        <p>Tài khoản của <strong>{item.fullName} ({item.email})</strong> sẽ bị xóa vĩnh viễn.
          Các lịch hẹn sắp tới sẽ bị hủy và thông tin nhận dạng sẽ được gỡ khỏi lịch sử khám.</p>
      ),
      async save() {
        await request('patients/' + item.id, { method: 'DELETE' });
        return 'Đã xóa vĩnh viễn tài khoản bệnh nhân.';
      },
    });
  }

  function toggleDoctorAccount(item) {
    const locked = !item.accountLocked;
    const label = locked ? 'Khóa tài khoản' : 'Mở khóa';
    setEditor({
      title: label, label, destructive: locked,
      fields: locked
        ? <p>{item.fullName} sẽ bị đăng xuất và không thể đăng nhập cho đến khi được mở khóa. Hồ sơ và lịch hẹn vẫn được giữ.</p>
        : <p>{item.fullName} sẽ có thể đăng nhập lại bằng tài khoản hiện tại.</p>,
      async save() {
        await request('doctors/' + item.id + '/access', { method: 'PATCH', data: { locked } });
        return locked ? 'Đã khóa tài khoản bác sĩ.' : 'Đã mở khóa tài khoản bác sĩ.';
      },
    });
  }

  function editAppointment(item, action) {
    if (action === 'view') {
      setEditor({
        title: 'Bệnh án',
        fields: (
          <DetailsContent route={'appointments/' + item.id + '/medical-record'} request={request} loadingText="Đang tải bệnh án…">
            {({ record }) => (
              <dl className="record-details">
                <dt>Bệnh nhân</dt><dd>{item.patientName}</dd>
                <dt>Triệu chứng và ghi nhận</dt><dd>{record.symptoms || '—'}</dd>
                <dt>Chẩn đoán</dt><dd>{record.diagnosis}</dd>
                <dt>Điều trị và dặn dò</dt><dd>{record.carePlan || '—'}</dd>
              </dl>
            )}
          </DetailsContent>
        ),
      });
      return;
    }
    if (action === 'record') {
      setEditor({
        title: 'Lập bệnh án', label: 'Lưu bệnh án',
        fields: (
          <>
            <p>Bệnh nhân <strong>{item.patientName}</strong></p>
            <Field label="Triệu chứng và ghi nhận" name="symptoms" type="textarea" maxLength={800} />
            <Field label="Chẩn đoán" name="diagnosis" type="textarea" maxLength={800} required />
            <Field label="Điều trị và dặn dò" name="carePlan" type="textarea" maxLength={1000} />
          </>
        ),
        async save(data) {
          await request('appointments/' + item.id + '/medical-record', { method: 'POST', data });
          return 'Đã lưu bệnh án và hoàn tất lịch khám.';
        },
      });
      return;
    }
    if (action === 'no_show') {
      setEditor({
        title: 'Không đến khám', label: 'Xác nhận hủy lịch', destructive: true,
        fields: <p>Xác nhận <strong>{item.patientName}</strong> không đến khám? Lịch hẹn sẽ chuyển sang <strong>Đã hủy</strong>.</p>,
        async save() {
          await request('appointments/' + item.id, { method: 'PATCH', data: { action } });
          return 'Đã hủy lịch vì bệnh nhân không đến khám.';
        },
      });
      return;
    }
    const cancelling = action === 'cancel';
    setEditor({
      title: cancelling ? 'Hủy lịch hẹn' : 'Xác nhận lịch hẹn',
      label: cancelling ? 'Hủy lịch' : 'Xác nhận',
      destructive: cancelling,
      fields: cancelling ? (
        <><p>Bệnh nhân sẽ thấy lý do hủy trên ứng dụng.</p><Field label="Lý do hủy" name="reason" type="textarea" required /></>
      ) : <p>Xác nhận lịch khám của {item.patientName}?</p>,
      async save({ reason }) {
        await request('appointments/' + item.id, { method: 'PATCH', data: { action, reason } });
        return cancelling ? 'Đã hủy lịch hẹn.' : 'Đã xác nhận lịch hẹn.';
      },
    });
  }

  const message = logoutError ? { text: logoutError, error: true } : notice;
  function renderRow(item) {
    if (section === 'appointments') return <AppointmentRow key={item.id} item={item} onAction={editAppointment} />;
    if (examining) return <ExaminationRow key={item.id} item={item} now={now} onAction={editAppointment} />;
    if (section === 'patients') return <PatientRow key={item.id} item={item} onView={viewPatient} onDelete={deletePatient} />;
    return <CatalogRow key={item.id} section={section} item={item} doctors={state.doctors}
      onEdit={editCatalog} onDelete={deleteDepartment} onToggleLock={toggleDoctorAccount} />;
  }
  return (
    <div className="workspace-body">
      <header className="workspace-bar">
        <label className="workspace-search">
          <Icon name="search" />
          <input type="search" name="query" aria-label={search} placeholder={search} value={filter.query ?? ''}
            onChange={event => setFilter({ ...filter, query: event.target.value })} />
        </label>
        <div className="identity">
          <span className="identity-icon"><Icon name="user" /></span>
          <div className="identity-name">
            <strong>{admin ? 'Quản trị viên' : account.fullName || account.email}</strong>
            <span className="role">{admin ? account.email : 'Bác sĩ'}</span>
          </div>
        </div>
      </header>
      <main className="main">
        {!examining && <h1 className="workspace-title">{admin ? 'Bảng điều khiển quản trị' : 'Bảng điều khiển bác sĩ'}</h1>}
        {message && <p className={'notice' + (message.error ? ' error' : '')} role="status">{message.text}</p>}
        <section className={'workspace-panel' + (examining ? ' examinations-panel' : '')} aria-labelledby="title">
          <header className="page-header">
            <div className="section-heading">
              <span className="section-icon"><Icon name={section} /></span>
              <div>
                <PanelTitle id="title">{title}</PanelTitle>
                {unit && state && <p>{data.length === count ? count : data.length + ' / ' + count} {unit}</p>}
              </div>
            </div>
            <div className="actions">
              {description && <p className="section-description">{description}</p>}
              <IconButton icon="refresh" label="Tải lại" disabled={loading} onClick={() => load()} />
              {add && state && !loading && (
                <button type="button" className="primary add-button" onClick={() => editCatalog()}><Icon name="plus" />{add}</button>
              )}
            </div>
          </header>
          {state && <Filters section={section} departments={state.departments} filter={filter} onChange={setFilter} />}
          <div className="results" aria-busy={loading}>
            {!state ? <p className="empty">{loading ? 'Đang tải dữ liệu…' : 'Không tải được dữ liệu.'}</p> : data.length ? (
              <table className={'table-' + section}>
                <thead><tr>{headings.map(heading => <th key={heading} scope="col">{heading}</th>)}</tr></thead>
                <tbody>{data.map(renderRow)}</tbody>
              </table>
            ) : <p className="empty">{count ? 'Không có kết quả phù hợp.' : empty ?? 'Chưa có ' + unit + '.'}</p>}
          </div>
        </section>
        {editor && <Editor editor={editor} onClose={() => setEditor(null)} onSaved={feedback => {
          setEditor(null);
          return load(feedback);
        }} />}
      </main>
    </div>
  );
}

function Workspace({ account, request, onLogout }) {
  const admin = account.role === 'admin';
  const available = admin ? ['doctors', 'patients', 'departments'] : ['appointments', 'examinations'];
  const [section, setSection] = useState(available[0]);
  const [logoutError, setLogoutError] = useState('');

  async function logout() {
    setLogoutError('');
    try {
      await request('logout', { method: 'POST', data: {} });
      onLogout();
    } catch (error) {
      setLogoutError(error.message);
    }
  }

  return (
    <div className="workspace">
      <aside className="sidebar">
        <Brand sidebar />
        <nav aria-label="Mục làm việc">
          {available.map(key => <button key={key} type="button" aria-current={key === section ? 'page' : undefined}
            onClick={() => { setLogoutError(''); setSection(key); }}>
            <Icon name={key} /><span>{sections[key].nav}</span>
          </button>)}
        </nav>
        <div className="sidebar-footer">
          <button className="logout" type="button" onClick={logout}><Icon name="logout" />Đăng xuất</button>
        </div>
      </aside>
      <Section key={section} section={section} account={account} request={request} logoutError={logoutError} />
    </div>
  );
}

function App() {
  const [account, setAccount] = useState(null);
  const [resettingSession, setResettingSession] = useState(true);
  const [sessionError, setSessionError] = useState('');

  useEffect(() => {
    const controller = new AbortController();
    api('logout', { method: 'POST', data: {}, signal: controller.signal })
      .catch(error => {
        if (!controller.signal.aborted && error.status !== 401) setSessionError(error.message);
      })
      .finally(() => {
        if (!controller.signal.aborted) setResettingSession(false);
      });
    return () => controller.abort();
  }, []);

  const request = useCallback(async (route, options) => {
    try {
      return await api(route, options);
    } catch (error) {
      if (error.status === 401 && !options?.signal?.aborted) {
        setSessionError(error.message);
        setAccount(null);
      }
      throw error;
    }
  }, []);

  if (account) {
    return <Workspace account={account} request={request} onLogout={() => setAccount(null)} />;
  }
  return <Login resettingSession={resettingSession} sessionError={sessionError} onLogin={newAccount => {
    setSessionError('');
    setAccount(newAccount);
  }} />;
}

createRoot(document.getElementById('root')).render(<App />);
