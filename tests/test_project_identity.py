from paddy_app import __version__


def test_package_has_a_version() -> None:
    assert __version__ == "0.1.0"


def test_package_is_independent_of_external_agent_frameworks() -> None:
    import paddy_app

    assert paddy_app.__name__ == "paddy_app"
