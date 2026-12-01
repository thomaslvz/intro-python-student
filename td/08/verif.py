"""
Ne pas modifier ce fichier. Il contient les tests automatisés pour
guider les étudiant.e.s dans les notebook.
"""

import traceback
import numpy as np
import inspect

SUCCESS_MSG = "✅ Tout va bien, vous pouvez continuer."
ERROR_MSG = """
❌ Vous n'avez pas correctement répondu à la question précédente.
Avez-vous testé votre code sur un/des exemple(s) ?
Si vous n'arrivez pas à corriger votre code, demandez autour de vous
ou appelez l'enseignant.
"""


def test_checker_func(func):
    def wrapper(*args, details=True, **kwargs):
        try:
            func(*args, **kwargs)
            print(SUCCESS_MSG)
        except AssertionError as error:
            print(ERROR_MSG)

            if details:
                if str(error):
                    print(f"\n💡 Indice : {error}")
                else:
                    print("\nDétails de l'erreur :")
                    frame = traceback.extract_tb(traceback.sys.exc_info()[2])[-1]
                    tested_function = args[0].__name__
                    print(
                        f"Test échoué : {frame.line.replace('f(', f'{tested_function}(')}"
                    )
        except Exception:
            print(ERROR_MSG)

    return wrapper


def test_checker_var(var):
    def wrapper(*args, details=True, **kwargs):
        try:
            var(*args, **kwargs)
            print(SUCCESS_MSG)
        except AssertionError as error:
            print(ERROR_MSG)

            if details:
                if str(error):
                    print(f"💡 Indice : {error}")
                else:
                    print("💡 Une des conditions du test n'est pas satisfaite.")
        except:
            print(ERROR_MSG)

    return wrapper


@test_checker_func
def check_CR(C, R):
    assert len(inspect.signature(C).parameters) == 1, (
        "La fonction C doit avoir un seul paramètre (q)."
    )
    assert C(0) is not None, "La fonction C doit retourner une valeur."
    assert len(inspect.signature(R).parameters) == 1, (
        "La fonction R doit avoir un seul paramètre (q)."
    )
    assert C(0) == 10, "La fonction C n'est pas correcte."
    assert C(1) == 20, "La fonction C n'est pas correcte."
    assert C(-1) == -12, "La fonction C n'est pas correcte."
    assert R(0) == 0, "La fonction R n'est pas correcte."
    assert R(1) == 10, "La fonction R n'est pas correcte."
    assert R(-1) == -10, "La fonction R n'est pas correcte."


@test_checker_func
def check_profit(pi):
    assert len(inspect.signature(pi).parameters) == 1, (
        "La fonction profit doit avoir un seul paramètre (q)."
    )
    assert pi(0) is not None, "La fonction profit doit retourner une valeur."
    assert pi(0) == -10, "La fonction profit n'est pas correcte."
    assert pi(1) == -10, "La fonction profit n'est pas correcte."
    assert pi(4) == 2, "La fonction profit n'est pas correcte."


@test_checker_var
def check_optim(q, pi):
    assert isinstance(q, float), (
        f"q_optim doit être un nombre flottant.\nActuellement, son type est {type(q)}."
    )
    assert q.round(4) == 3.5275, "Erreur sur le nombre q_optim."
    assert isinstance(pi, float), (
        f"profit_max doit être un nombre flottant.\nActuellement, son type est {type(pi)}."
    )
    assert pi.round(4) == 3.1285, "Erreur sur le nombre profit_max."


@test_checker_func
def check_utility(f):
    assert len(inspect.signature(f).parameters) == 1, (
        "La fonction utility doit avoir un seul paramètre (X)."
    )
    assert np.isclose(f([1.0, 1.0]), 1.0)
    assert np.isclose(f([4.0, 1.0]), 4.0**0.4)
    assert np.isclose(f([1.0, 4.0]), 4.0**0.6)
    assert np.isclose(f([4.0, 9.0]), 4.0**0.4 * 9.0**0.6)


@test_checker_func
def check_constraint(budget_constraint):
    assert np.isclose(budget_constraint([0, 0]), -120)
    assert np.isclose(budget_constraint([30, 0]), 0)
    assert np.isclose(budget_constraint([0, 60]), 0)
    assert np.isclose(budget_constraint([10, 20]), -40)
    assert np.isclose(budget_constraint([20, 20]), 0)
