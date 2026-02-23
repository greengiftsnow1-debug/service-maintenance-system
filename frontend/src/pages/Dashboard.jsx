
import { useAuth } from '../hooks/useAuth';
import { useNavigate } from 'react-router-dom';

export default function Dashboard() {
  const { user, logout } = useAuth();
  const navigate = useNavigate();

  const handleLogout = () => {
    logout();
    navigate('/login');
  };

  return (
    <div style={{ padding: '20px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between' }}>
        <h1>Dashboard</h1>
        <button onClick={handleLogout} style={{ padding: '10px' }}>
          Logout
        </button>
      </div>
      
      <div style={{ backgroundColor: '#f0f0f0', padding: '20px', borderRadius: '8px' }}>
        <h2>Welcome, {user?.full_name || user?.email}!</h2>
        <p>Role: {user?.role}</p>
      </div>

      <div style={{ marginTop: '20px' }}>
        <h3>Quick Stats</h3>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: '10px' }}>
          <div style={{ backgroundColor: '#e3f2fd', padding: '15px', borderRadius: '8px' }}>
            <p>Total Assets</p>
            <h3>--</h3>
          </div>
          <div style={{ backgroundColor: '#fff3e0', padding: '15px', borderRadius: '8px' }}>
            <p>Under Service</p>
            <h3>--</h3>
          </div>
          <div style={{ backgroundColor: '#f3e5f5', padding: '15px', borderRadius: '8px' }}>
            <p>Total Tickets</p>
            <h3>--</h3>
          </div>
        </div>
      </div>
    </div>
  );
}
