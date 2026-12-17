import json
import unittest
from unittest.mock import Mock, patch

from notebooks import dispatch_pro_publication as publication


SNAPSHOT = "20261217T083800Z-be982a32"


class DispatchTest(unittest.TestCase):
    def test_exact_snapshot_and_run_id(self):
        response = Mock(status=200)
        response.read.return_value = b'{"workflow_run_id":123}'
        with patch.object(publication.http.client, "HTTPSConnection") as factory:
            connection = factory.return_value
            connection.getresponse.return_value = response
            url = publication.dispatch(SNAPSHOT, "test-secret")
        method, path, body, _ = connection.request.call_args.args
        self.assertEqual((method, path), (
            "POST", "/repos/KaiTardor/COC_App/actions/workflows/web-publication-pro.yml/dispatches",
        ))
        self.assertEqual(json.loads(body), {
            "ref": "main", "inputs": {"environment": "pro", "operation": "publish", "source": SNAPSHOT},
        })
        self.assertEqual(url, "https://github.com/KaiTardor/COC_App/actions/runs/123")

    def test_transient_errors_retry_same_request_with_a_limit(self):
        unavailable = Mock(status=503)
        unavailable.getheader.return_value = None
        with patch.object(publication.http.client, "HTTPSConnection") as factory, \
             patch.object(publication.time, "sleep") as pause:
            connection = factory.return_value
            connection.getresponse.side_effect = [TimeoutError(), unavailable, unavailable]
            with self.assertRaisesRegex(RuntimeError, "could not be confirmed.*HTTP 503"):
                publication.dispatch(SNAPSHOT, "test-secret")
        self.assertEqual(connection.request.call_count, 3)
        self.assertEqual(len(set(call.args[2] for call in connection.request.call_args_list)), 1)
        self.assertEqual(pause.call_count, 2)

    def test_rejected_authentication_does_not_retry(self):
        response = Mock(status=401)
        with patch.object(publication.http.client, "HTTPSConnection") as factory:
            factory.return_value.getresponse.return_value = response
            with self.assertRaisesRegex(RuntimeError, "HTTP 401") as error:
                publication.dispatch(SNAPSHOT, "test-secret")
        self.assertNotIn("test-secret", str(error.exception))
        factory.assert_called_once()

    def test_invalid_export_id_is_rejected_before_credentials_are_read(self):
        dbutils = Mock()
        dbutils.widgets.get.return_value = "latest"
        with self.assertRaisesRegex(ValueError, "exact PRO snapshot_id"):
            publication.main(dbutils)
        dbutils.secrets.get.assert_not_called()


if __name__ == "__main__":
    unittest.main()
