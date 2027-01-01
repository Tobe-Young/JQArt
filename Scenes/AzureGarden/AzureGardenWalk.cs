using UnityEngine;

namespace AzureGarden
{
    // Only the standalone Editor preview handles input. The game supplies its own player.
    [RequireComponent(typeof(Camera))]
    public sealed class AzureGardenWalk : MonoBehaviour
    {
        [SerializeField] private Transform[] viewpoints;
#if UNITY_EDITOR
        private CharacterController walker;
        private float pitch;
        private float yaw;
        private float fall;
        private Camera lens;

        private void Start()
        {
            if (UnityEngine.SceneManagement.SceneManager.sceneCount != 1)
            {
                enabled = false;
                return;
            }
            lens = GetComponent<Camera>();
            var body = new GameObject("游览 · 临时角色");
            body.transform.position = transform.position - Vector3.up * 1.62f;
            walker = body.AddComponent<CharacterController>();
            walker.height = 1.76f;
            walker.radius = .27f;
            walker.center = Vector3.up * .89f;
            walker.stepOffset = .32f;
            walker.skinWidth = .028f;
            SetLook(transform);
        }

        private void SetLook(Transform target)
        {
            yaw = target.eulerAngles.y;
            pitch = Mathf.DeltaAngle(0, target.eulerAngles.x);
        }

        private void Update()
        {
            if (!walker) return;
            for (int i = 0; i < viewpoints.Length; ++i)
            {
                if (!Input.GetKeyDown((KeyCode)((int)KeyCode.Alpha1+i)) || !viewpoints[i]) continue;
                var mark = viewpoints[i];
                walker.enabled = false;
                walker.transform.position = mark.position - Vector3.up * 1.62f;
                walker.enabled = true;
                fall = 0;
                SetLook(mark);
                lens.fieldOfView = i == 3 ? 88 : 70;
            }
            if (Input.GetMouseButton(1))
            {
                yaw += Input.GetAxisRaw("Mouse X") * 2.1f;
                pitch = Mathf.Clamp(pitch - Input.GetAxisRaw("Mouse Y") * 2.1f, -89, 89);
            }
            float x = (Input.GetKey(KeyCode.D)?1:0)-(Input.GetKey(KeyCode.A)?1:0);
            float z = (Input.GetKey(KeyCode.W)?1:0)-(Input.GetKey(KeyCode.S)?1:0);
            float dt = Mathf.Min(.06f, Time.deltaTime);
            var velocity = Quaternion.Euler(0, yaw, 0) * new Vector3(x,0,z).normalized;
            velocity *= Input.GetKey(KeyCode.LeftShift) ? 7.5f : 3.5f;
            fall = walker.isGrounded ? -3 : Mathf.Max(-22,fall-24*dt);
            velocity.y = fall;
            walker.Move(velocity * dt);
            transform.SetPositionAndRotation(walker.transform.position + Vector3.up*1.62f, Quaternion.Euler(pitch,yaw,0));
        }

        private void OnDestroy()
        {
            if (walker) Destroy(walker.gameObject);
        }
#endif
    }
}
